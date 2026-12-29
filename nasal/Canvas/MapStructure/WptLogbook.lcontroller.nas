#
# WptLogbook (Logbook Flight Plan Waypoints) Layer Controller.
#
# Reuses FGData's WPT.symbol and WPT.scontroller to render waypoints from the
# saved flight plan associated with the currently selected track frame.
#

var WptLogbookController = {
    parents: [SymbolLayer.Controller],
    name: 'WptLogbook',

    #
    # Constructor.
    #
    # @param  hash  layer  SymbolLayer instance.
    # @return hash
    #
    new: func(layer) {
        var m = {
            parents: [WptLogbookController],
            layer: layer,
            options: layer.options,
            map: layer.map,
            listeners: [],
            _cachedResult: [],
            _lastPlanId: nil,
            _lastWaypoints: nil,
        };

        layer.searcher._equals = func(left, right) left.equals(right);

        m.addVisibilityListener();

        return m;
    },

    #
    # Destructor. Remove all registered listeners.
    #
    # @return void
    #
    del: func {
        foreach (var listener; me.listeners) {
            removelistener(listener);
        }
    },

    #
    # Build waypoint models for the active frame's flight_plan_id.
    #
    # @return vector
    #
    searchCmd: func {
        var flightModel = me.options.model;
        if (flightModel == nil) {
            me._resetCache();
            return me._cachedResult;
        }

        var planId = flightModel.getCurrentFlightPlanId();
        var waypoints = flightModel.getCurrentFlightPlanWaypoints();

        if (planId == me._lastPlanId and waypoints == me._lastWaypoints) {
            return me._cachedResult;
        }

        me._lastPlanId = planId;
        me._lastWaypoints = waypoints;

        if (planId == nil or waypoints == nil or size(waypoints) == 0) {
            me._cachedResult = [];
            return me._cachedResult;
        }

        var result = [];

        foreach (var wp; waypoints) {
            if (wp.wp_type == 'discontinuity' or wp.wp_type == 'vectors') {
                continue;
            }

            if (wp.lat == nil or wp.lon == nil) {
                continue;
            }

            var name = wp.ident == nil ? '' : wp.ident;
            if (wp.alt_cstr != nil and wp.alt_cstr != 0) {
                name ~= "\n" ~ wp.alt_cstr;
            }

            append(result, {
                planId: planId,
                idx: int(wp.seq),
                name: name,
                lat: wp.lat,
                lon: wp.lon,
                equals: func(other) {
                    if (me == other) {
                        return true;
                    }

                    return me.planId == other.planId
                        and me.idx == other.idx
                        and me.name == other.name
                        and me.lat == other.lat
                        and me.lon == other.lon;
                },
            });
        }

        me._cachedResult = result;
        return result;
    },

    #
    # Reset cached waypoint models.
    #
    # @return void
    #
    _resetCache: func {
        me._cachedResult = [];
        me._lastPlanId = nil;
        me._lastWaypoints = nil;
    },
};

SymbolLayer.Controller.add(WptLogbookController.name, WptLogbookController);

SymbolLayer.add(WptLogbookController.name, {
    parents: [MultiSymbolLayer],
    type: 'WPT', # WPT.symbol & WPT.scontroller from FGData
    df_controller: WptLogbookController,
    df_priority: nil,
    df_options: {
        model: nil,
        current_wp_node: nil,
        max_zoom_label_nm: 80,
    },
});
