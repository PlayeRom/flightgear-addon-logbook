#
# LOGBOOK_APS (Logbook Aircraft Position) Layer Controller.
#
# Positions the aircraft symbol at the currently selected frame in FlightMap.
#

var name = 'LOGBOOK_APS';
var parents = [SymbolLayer.Controller];
var __self__ = caller(0)[0];

SymbolLayer.Controller.add(name, __self__);

SymbolLayer.add(name, {
    parents: [SingleSymbolLayer],
    # type: 'APS', # APS.symbol from FGData
    type: name, # symbol
    df_controller: __self__,
    df_priority: 20,
    df_options: {
        model: nil,
    },
});

var new = func(layer) {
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
        parents: [__self__],
        _layer: layer,
        _model: coord,
    };
};

var del = func;

##
# Retrieves current aircraft heading in degrees.
#
# @return double  Heading in degrees.
#
var getHeading = func {
    var flightModel = me._layer.options.model;
    if (flightModel == nil or flightModel.getTrackItemsSize() == 0) {
        return 0;
    }

    var track = flightModel.getCurrentTrackItem();
    if (track == nil) {
        return 0;
    }

    return track.heading_true;
};