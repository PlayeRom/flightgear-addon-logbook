#
# Logbook Map Controller.
#
# Event-driven controller (no background timers) for Logbook FlightMap.
# Updates the aircraft symbol and active tile layer immediately while
# throttling heavy NavDB symbol layers during playback or stepping.
#

var LogbookController = {
    parents: [Map.Controller],
    name: 'Logbook',

    #
    # Constructor.
    #
    # @param  hash  map          canvas.Map instance.
    # @param  ghost flightModel  FlightMap widget model.
    # @return hash
    # @override Map.Controller
    #
    new: func(map, flightModel = nil) {
        var m = {
            parents: [LogbookController],
            map: map,
            _flightModel: flightModel,
            _pos: geo.Coord.new(),
            _hdg: 0,
            _alt: 0,
            _lastFullUpdateTime: 0,
            _lastFullUpdateLat: nil,
            _lastFullUpdateLon: nil,
            _lastFlightPlanId: nil,
        };

        m._pos.set_latlon(0.0, 0.0);
        m.updatePos(updateLayers: false);

        return m;
    },

    #
    # Destructor.
    #
    # @param  hash  map  canvas.Map instance.
    # @return void
    # @override Map.Controller
    #
    del: func(map) {
        if (map != me.map) {
            die();
        }

        call(Map.Controller.del, [map], me);
    },

    #
    # @return double  Current map heading in degrees.
    #
    getHeading: func {
        return me._hdg;
    },

    #
    # @return double  Current map altitude in feet.
    #
    getAltitude: func {
        return me._alt;
    },

    #
    # @return vector  [lat, lon]
    # @override Map.Controller
    #
    get_position: func {
        return [
            me._pos.lat(),
            me._pos.lon(),
        ];
    },

    #
    # Apply calculated course and distance after panning the map.
    #
    # @param  double  course  Course in degrees.
    # @param  double  distM   Distance in meters.
    # @return void
    #
    _applyPanCourseDistance: func(course, distM) {
        me._pos.apply_course_distance(course, distM);
        me.updatePos(updateLayers: false);
    },

    #
    # Push current position to canvas.Map and optionally trigger layer updates.
    #
    # @param  bool  updateLayers
    # @return void
    #
    updatePos: func(updateLayers = true) {
        me.map.setPos(
            lat: me._pos.lat(),
            lon: me._pos.lon(),
            hdg: me._hdg,
            alt: me._alt,
        );

        if (updateLayers) {
            me.map.update();
        }
    },

    #
    # Update map for the given track frame without unnecessary NavDB re-queries.
    #
    # @param  hash  track        Current track item hash.
    # @param  bool  forceUpdate  If true, force refreshing all heavy layers.
    # @return void
    #
    updateTrack: func(track, forceUpdate = false) {
        if (me._flightModel == nil or track == nil) {
            return;
        }

        me._flightModel.syncCurrentWpNode(track);

        var currentPlanId = me._flightModel.getCurrentFlightPlanId();
        var isPlanChanged = (currentPlanId != me._lastFlightPlanId or forceUpdate);
        if (isPlanChanged) {
            me._lastFlightPlanId = currentPlanId;
            me._updateLayer("RteLogbook");
            me._updateLayer("WptLogbook");
        }

        if (!me._flightModel.isCenterOnAircraft()) {
            me._updateLayer("ApsLogbook");
            if (me._flightModel._isLiveUpdateMode or forceUpdate) {
                me._updateLayer("FltLogbook");
            }
            return;
        }

        me._pos.set_latlon(track.lat, track.lon);
        me.updatePos(updateLayers: false);

        me._updateLayer("ApsLogbook");

        var updateFltNow = (me._flightModel._isLiveUpdateMode or forceUpdate);
        if (updateFltNow) {
            me._updateLayer("FltLogbook");
        }

        var provider = me._flightModel.getMapProvider();
        me._updateLayer(provider);

        if (me._shouldUpdateHeavyLayers(track.lat, track.lon, forceUpdate)) {
            me._lastFullUpdateTime = systime();
            me._lastFullUpdateLat  = track.lat;
            me._lastFullUpdateLon  = track.lon;

            me.map.update(func(layer) {
                return layer.type != "ApsLogbook"
                    and layer.type != provider
                    and layer.type != "RteLogbook"
                    and layer.type != "WptLogbook"
                    and (!updateFltNow or layer.type != "FltLogbook");
            });
        }
    },

    #
    # Update a single MapStructure layer immediately if it exists and is visible.
    #
    # @param  string  layerName
    # @return void
    #
    _updateLayer: func(layerName) {
        var layer = me.map.getLayer(layerName);
        if (layer != nil and layer.getVisible()) {
            layer.update();
        }
    },

    #
    # Check whether heavy symbol/NavDB layers should be refreshed for the new position.
    #
    # @param  double  lat
    # @param  double  lon
    # @param  bool    forceUpdate
    # @return bool
    #
    _shouldUpdateHeavyLayers: func(lat, lon, forceUpdate) {
        if (forceUpdate or me._lastFullUpdateTime == 0 or me._lastFullUpdateLat == nil) {
            return true;
        }

        var rangeDeg = (me.map.getRange() or 10) / 60.0;
        var latDrift = math.abs(lat - me._lastFullUpdateLat);
        var lonDrift = math.abs(geo.normdeg180(lon - me._lastFullUpdateLon));

        # Immediate refresh on large jumps (e.g. |<<, >>|, clicking far on the track)
        if (latDrift > rangeDeg * 0.25 or lonDrift > rangeDeg * 0.25) {
            return true;
        }

        # Throttled refresh during continuous stepping / playback
        return (systime() - me._lastFullUpdateTime > 0.4)
            and (latDrift > rangeDeg * 0.02 or lonDrift > rangeDeg * 0.02);
    },
};

Map.Controller.add(LogbookController.name, LogbookController);
