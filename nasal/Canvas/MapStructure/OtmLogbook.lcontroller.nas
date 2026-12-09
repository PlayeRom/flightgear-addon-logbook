#
# OtmLogbook (OpenTopoMap) Layer Controller.
#
# Tile overlay for OpenTopoMap, cached locally to $FG_HOME/cache/maps/otm-cache/{z}/{x}/{y}.png
#
# TODO: Problem: sending too many requests may cause the OTM server to return
# tiles displaying a message indicating that the server has been overloaded.
# These tiles will be stored in the cache, preventing the correct tiles from being downloaded again!
# The tiles displaying this message are 10159 bytes in size and can be removed using the following command:
# find . -type f -size 10159c -delete
#
# Diff by file:
# Valid file  : PNG image data, 256 x 256, 8-bit colormap, non-interlaced
# Invalid file: PNG image data, 256 x 256, 8-bit/color RGBA, non-interlaced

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
