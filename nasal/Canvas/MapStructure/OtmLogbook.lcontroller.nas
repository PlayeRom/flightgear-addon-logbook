#
# OtmLogbook (OpenTopoMap) Layer Controller.
#
# Tile overlay for OpenTopoMap, cached locally to $FG_HOME/cache/maps/otm-cache/{z}/{x}/{y}.png
#

var OtmLogbookController = {
    parents: [OverlayLayer.Controller],
    name: 'OtmLogbook',

    #
    # Constructor.
    #
    # @param  hash  layer  OverlayLayer instance.
    # @return hash
    #
    new: func(layer) {
        var m = {
            parents: [OtmLogbookController],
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
    },

    #
    # @return void
    #
    updateLayer: func {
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
};

OverlayLayer.Controller.add(OtmLogbookController.name, OtmLogbookController);

TileLayer.add(OtmLogbookController.name, {
    parents: [TileLayer],
    type: OtmLogbookController.name,
    df_controller: OtmLogbookController,
    df_priority: nil,
    df_style: {
        color_bg: nil,
        color_fill: nil,
    },
});
