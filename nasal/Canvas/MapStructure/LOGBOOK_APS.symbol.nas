#
# LOGBOOK_APS (Logbook Aircraft Position) Symbol.
#
# Renders the aircraft SVG icon centered on its geographic position and
# rotated to the recorded true heading of the current track frame.
#

var name = 'LOGBOOK_APS';
var parents = [SVGSymbol];
var __self__ = caller(0)[0];

DotSymbol.makeInstance(name, __self__);

var df_style = {
    scale_factor: 1.0,
    translate: nil,
    svg_path: 'Textures/plane-top.svg',
};

var element_id = 'logbook-airplane';

var draw = func {
    # Rotates the aircraft symbol according to current heading and map orientation.
    var rotate = me.layer.controller.getHeading() - me.layer.map.getHdg();
    me.element.setRotation(rotate * D2R);
};
