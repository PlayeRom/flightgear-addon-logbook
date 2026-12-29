#
# RteLogbook (Logbook Flight Plan Route) Layer Controller.
#
# Reuses FGData's RTE.symbol to render the saved flight plan route associated
# with the currently selected track frame in FlightMap.
#

var RteLogbookController = {
    parents: [SymbolLayer.Controller],
    name: 'RteLogbook',

    #
    # Constructor.
    #
    # @param  hash  layer  SymbolLayer instance.
    # @return hash
    #
    new: func(layer) {
        var m = {
            parents: [RteLogbookController],
            layer: layer,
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
    # Build route polyline data for the active frame's flight_plan_id.
    #
    # @return vector
    #
    searchCmd: func {
        var flightModel = me.layer.options.model;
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

        if (planId == nil or waypoints == nil or size(waypoints) < 2) {
            me._cachedResult = [];
            return me._cachedResult;
        }

        var coords = [];
        var discontinuity = false;

        foreach (var wp; waypoints) {
            if (wp.wp_type == 'discontinuity' or wp.wp_type == 'vectors') {
                discontinuity = true;
                continue;
            }

            if (wp.lat == nil or wp.lon == nil) {
                continue;
            }

            if (discontinuity) {
                append(coords, {}, { lon: wp.lon, lat: wp.lat });
                discontinuity = false;
            } else {
                append(coords, { lon: wp.lon, lat: wp.lat });
            }
        }

        if (size(coords) < 2) {
            me._cachedResult = [];
            return me._cachedResult;
        }

        me._cachedResult = [
            {
                id: 'logbook-plan-' ~ planId,
                type: 'current',
                path: coords,
                equals: func(o) me.id == o.id,
            },
        ];

        return me._cachedResult;
    },

    #
    # Reset cached route data.
    #
    # @return void
    #
    _resetCache: func {
        me._cachedResult = [];
        me._lastPlanId = nil;
        me._lastWaypoints = nil;
    },
};

SymbolLayer.Controller.add(RteLogbookController.name, RteLogbookController);

SymbolLayer.add(RteLogbookController.name, {
    parents: [MultiSymbolLayer],
    type: 'RTE', # RTE.symbol from FGData
    df_controller: RteLogbookController,
    df_priority: nil,
    df_options: {
        model: nil,
    },
});
