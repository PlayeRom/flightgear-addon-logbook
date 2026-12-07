#
# LOGBOOK_OTM (OpenTopoMap) Layer Controller.
#
# Tile overlay for OpenTopoMap, cached locally to $FG_HOME/cache/maps/opentopomap-cache/{z}/{x}/{y}.png
#

var name = 'LOGBOOK_OTM';
var parents = [OverlayLayer.Controller];
var __self__ = caller(0)[0];

OverlayLayer.Controller.add(name, __self__);

TileLayer.add(name, {
    parents: [TileLayer],
    type: name,
    df_controller: __self__,
    df_style: {
        # Optional [r, g, b, a] color with alpha channel applied to each tile
        # to adjust the map color tone or opacity (nil = original tile colors).
        color_fill: nil,
    },
});

var new = func(layer) {
    var m = {
        parents: [__self__],
        layer: layer,
        map: layer.map,
        listeners: [],
    };

    layer.makeURL  = string.compileTemplate('https://tile.opentopomap.org/{z}/{x}/{y}.png');
    layer.makePath = string.compileTemplate(layer.mapsBase ~ '/otm-cache/{z}/{x}/{y}.png');

    layer.maxZoom = 17;
    layer.minZoom = 1;

    m.addVisibilityListener();
    m.addRangeListener();
    m.addScreenRangeListener();

    return m;
};

var updateLayer = func {
};

var del = func {
    foreach (var listener; me.listeners) {
        removelistener(listener);
    }
};
