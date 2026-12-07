#
# ApsLogbook (Logbook Aircraft Position) Symbol.
#
# Renders the aircraft SVG icon centered on its geographic position and
# rotated to the recorded true heading of the current track frame.
#

var ApsLogbookSymbol = {
    parents: [SVGSymbol],
    name: 'ApsLogbook',
    element_id: 'logbook-airplane',

    df_style: {
        scale_factor: 1.0,
        translate: nil,
        svg_path: 'Textures/plane-top.svg',
    },

    #
    # Rotate the aircraft symbol according to current heading and map orientation.
    #
    # @return void
    #
    draw: func {
        var rotate = me.layer.controller.getHeading() - me.layer.map.getHdg();
        me.element.setRotation(rotate * D2R);
    },
};

DotSymbol.makeInstance(ApsLogbookSymbol.name, ApsLogbookSymbol);
