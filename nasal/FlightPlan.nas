#
# Logbook - Add-on for FlightGear
#
# Written and developer by Roman Ludwicki (PlayeRom, SP-ROM)
#
# Copyright (C) 2026 Roman Ludwicki
#
# Logbook is an Open Source project and it is licensed
# under the GNU Public License v3 (GPLv3)
#

#
# FlightPlan class monitors Route Manager changes via property listeners
# and saves new flight plan versions to SQLite only when the active route changes.
#
var FlightPlan = {
    #
    # Constructor.
    #
    # @param  hash  storage  Storage object.
    # @return hash
    #
    new: func(storage) {
        var obj = {
            parents               : [FlightPlan],
            _storage              : storage,
            _isUsingSQLite        : Utils.isUsingSQLite(),
            _activeNode           : props.globals.getNode("/autopilot/route-manager/active", true),
            _currentWpNode        : props.globals.getNode("/autopilot/route-manager/current-wp", true),
            _editedSignalNode     : props.globals.getNode("/autopilot/route-manager/signals/edited", true),
            _changedSignalNode    : props.globals.getNode("/autopilot/route-manager/signals/flightplan-changed", true),
            _isActive             : false,
            _isDirty              : true,
            _currentLogbookId     : nil,
            _currentFlightPlanId  : nil,
            _lastPlanSize         : 0,
            _savedPlansBySignature: std.Hash.new(),
            _listeners            : Listeners.new(),
        };

        obj._setListeners();

        return obj;
    },

    #
    # Destructor.
    #
    # @return void
    #
    del: func {
        me._listeners.del();
    },

    #
    # Register Route Manager listeners to detect activation and route edits.
    #
    # @return void
    #
    _setListeners: func {
        me._listeners.add(
            node: me._activeNode,
            code: func(node) {
                me._isActive = node.getBoolValue();
                me._isDirty  = true;
            },
            init: true,
            type: Listeners.ON_CHANGE_ONLY,
        );

        me._listeners.add(
            node: me._editedSignalNode,
            code: func {
                me._isDirty = true;
            },
            init: false,
            type: Listeners.ON_WRITE_ALWAYS,
        );

        me._listeners.add(
            node: me._changedSignalNode,
            code: func {
                me._isDirty = true;
            },
            init: false,
            type: Listeners.ON_WRITE_ALWAYS,
        );
    },

    #
    # Reset cached flight plan state after finishing or deleting a flight.
    #
    # @return void
    #
    reset: func {
        me._currentLogbookId    = nil;
        me._currentFlightPlanId = nil;
        me._lastPlanSize        = 0;
        me._savedPlansBySignature.clear();
        me._isActive            = me._activeNode.getBoolValue();
        me._isDirty             = true;
    },

    #
    # Get index of the currently active target waypoint, or nil when route is inactive.
    #
    # @return int|nil
    #
    getCurrentWp: func {
        if (!me._isActive) {
            return nil;
        }

        var currentWp = me._currentWpNode.getValue();
        if (currentWp == nil or currentWp < 0) {
            return nil;
        }

        return int(currentWp);
    },

    #
    # Resolve active `flight_plan_id` (saving a new plan to SQLite only if dirty)
    # and attach `flight_plan_id` and `current_wp` to the given tracker frame hash.
    #
    # @param  int|nil  logbookId
    # @param  hash|nil  trackPoint
    # @return void
    #
    bindTrackPoint: func(logbookId, trackPoint) {
        if (trackPoint == nil) {
            return;
        }

        if (!me._isUsingSQLite or logbookId == nil) {
            trackPoint.flight_plan_id = nil;
            if (!me._isActive) {
                trackPoint.current_wp = nil;
            }
            return;
        }

        if (me._currentLogbookId != logbookId) {
            me._currentLogbookId    = logbookId;
            me._currentFlightPlanId = nil;
            me._lastPlanSize        = 0;
            me._savedPlansBySignature.clear();
            me._isDirty             = true;
        }

        if (me._isDirty) {
            me._syncFlightPlan(logbookId);
        }

        trackPoint.flight_plan_id = me._currentFlightPlanId;

        if (me._currentFlightPlanId == nil) {
            trackPoint.current_wp = nil;
            return;
        }

        if (!contains(trackPoint, "current_wp")
            or trackPoint.current_wp == nil
            or (me._lastPlanSize > 0 and trackPoint.current_wp >= me._lastPlanSize)
        ) {
            trackPoint.current_wp = me.getCurrentWp();
        }
    },

    #
    # Synchronize current active flight plan with SQLite when marked dirty by listeners.
    #
    # @param  int  logbookId
    # @return void
    #
    _syncFlightPlan: func(logbookId) {
        me._isDirty  = false;
        me._isActive = me._activeNode.getBoolValue();

        if (!me._isActive) {
            me._currentFlightPlanId = nil;
            me._lastPlanSize = 0;
            return;
        }

        var waypoints = me._extractWaypoints();
        var count = size(waypoints);
        if (count == 0) {
            me._currentFlightPlanId = nil;
            me._lastPlanSize = 0;
            return;
        }

        me._lastPlanSize = count;

        var signature = me._buildSignature(waypoints);
        if (me._savedPlansBySignature.contains(signature)) {
            me._currentFlightPlanId = me._savedPlansBySignature.get(signature);
            return;
        }

        var planId = me._storage.addFlightPlan(logbookId, waypoints);
        if (planId != nil) {
            me._savedPlansBySignature.set(signature, planId);
        }

        me._currentFlightPlanId = planId;
    },

    #
    # Extract all waypoint legs from FlightGear's active `flightplan()`.
    #
    # @return vector  Vector of waypoint hashes.
    #
    _extractWaypoints: func {
        var fp = me._tryGet(func flightplan());
        if (fp == nil) {
            return [];
        }

        var planSize = me._tryGet(func fp.getPlanSize());
        if (planSize == nil or planSize <= 0) {
            return [];
        }

        var waypoints = [];
        for (var i = 0; i < planSize; i += 1) {
            var wp = me._tryGet(func fp.getWP(i));
            if (wp == nil) {
                continue;
            }

            var wpType = me._tryGet(func wp.wp_type);
            var wpRole = me._tryGet(func wp.wp_role);
            var ident  = me._tryGet(func wp.wp_name);
            if (ident == nil or ident == "") {
                ident = me._tryGet(func wp.id);
            }

            var lat = nil;
            var lon = nil;
            if (wpType != "discontinuity" and wpType != "vectors") {
                lat = me._tryGet(func wp.lat);
                lon = me._tryGet(func wp.lon);
            }

            var altCstrType = me._tryGet(func wp.alt_cstr_type);
            var altCstr     = me._tryGet(func wp.alt_cstr);
            if (altCstrType == nil and altCstr == 0) {
                altCstr = nil;
            }

            var speedCstrType = me._tryGet(func wp.speed_cstr_type);
            var speedCstr     = me._tryGet(func wp.speed_cstr);
            if (speedCstrType == nil and speedCstr == 0) {
                speedCstr = nil;
            }

            append(waypoints, {
                seq            : i,
                ident          : ident,
                lat            : lat,
                lon            : lon,
                alt_cstr       : altCstr,
                alt_cstr_type  : altCstrType,
                speed_cstr     : speedCstr,
                speed_cstr_type: speedCstrType,
                wp_type        : wpType,
                wp_role        : wpRole,
            });
        }

        return waypoints;
    },

    #
    # Build deterministic string signature of extracted waypoints to detect actual route changes.
    #
    # @param  vector  waypoints
    # @return string
    #
    _buildSignature: func(waypoints) {
        var parts = [];

        foreach (var wp; waypoints) {
            append(parts, format(
                "{:d}|{}|{}|{}|{}|{}|{}|{}|{}|{}",
                wp.seq,
                wp.ident == nil ? "" : wp.ident,
                wp.lat == nil ? "" : format("{:.6f}", wp.lat),
                wp.lon == nil ? "" : format("{:.6f}", wp.lon),
                wp.alt_cstr == nil ? "" : format("{:.1f}", wp.alt_cstr),
                wp.alt_cstr_type == nil ? "" : wp.alt_cstr_type,
                wp.speed_cstr == nil ? "" : format("{:.1f}", wp.speed_cstr),
                wp.speed_cstr_type == nil ? "" : wp.speed_cstr_type,
                wp.wp_type == nil ? "" : wp.wp_type,
                wp.wp_role == nil ? "" : wp.wp_role,
            ));
        }

        return string.join(";", parts);
    },

    #
    # Execute a getter closure safely and return nil if any C++ ghost error occurs.
    #
    # @param  func  getter
    # @return mixed
    #
    _tryGet: func(getter) {
        var errors = [];
        var result = call(getter, [], nil, nil, errors);

        return size(errors) ? nil : result;
    },
};
