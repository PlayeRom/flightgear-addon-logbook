#
# ApsLogbook (Logbook Aircraft Position) Layer Controller.
#
# Positions the aircraft symbol at the currently selected frame in FlightMap.
#

var ApsLogbookController = {
    parents: [SymbolLayer.Controller],
    name: 'ApsLogbook',

    #
    # Constructor.
    #
    # @param  hash  layer  SymbolLayer instance.
    # @return hash
    #
    new: func(layer) {
        var flightModel = layer.options.model;
        var coord = geo.Coord.new();

        coord.update = func {
            if (flightModel == nil or flightModel.getTrackItemsSize() == 0) {
                return;
            }

            var track = flightModel.getCurrentTrackItem();
            if (track != nil) {
                coord.set_latlon(track.lat, track.lon);
            }
        };

        coord.update();

        return {
            parents: [ApsLogbookController],
            _layer: layer,
            _model: coord,
        };
    },

    #
    # Destructor.
    #
    # @return void
    #
    del: func,

    #
    # Retrieves current aircraft heading in degrees.
    #
    # @return double  Heading in degrees.
    #
    getHeading: func {
        var flightModel = me._layer.options.model;
        if (flightModel == nil or flightModel.getTrackItemsSize() == 0) {
            return 0;
        }

        var track = flightModel.getCurrentTrackItem();
        if (track == nil) {
            return 0;
        }

        return track.heading_true;
    },
};

SymbolLayer.Controller.add(ApsLogbookController.name, ApsLogbookController);

SymbolLayer.add(ApsLogbookController.name, {
    parents: [SingleSymbolLayer],
    # type: 'APS', # APS.symbol from FGData
    type: ApsLogbookController.name, # symbol
    df_controller: ApsLogbookController,
    df_priority: nil,
    df_options: {
        model: nil,
    },
});
