#
# MapButtons - Add-on for FlightGear
#
# Written and developer by Roman Ludwicki (PlayeRom, SP-ROM)
#
# Copyright (C) 2024 Roman Ludwicki
#
# MapButtons component is an Open Source project and it is licensed
# under the GNU Public License v3 (GPLv3)
#

#
# Class for drawing and handling buttons drawn on a FlightMap widget.
#
var MapButtons = {
    #
    # Constructor.
    #
    # @return hash
    #
    new: func {
        return {
            parents: [MapButtons],
            _BUTTON_SIZE: 30, # button size in pixels
            _PROVIDER_ICON_SIZE: 22, # PNG icon size inside provider button
            _POS_X: 20,
            _POS_Y: 50,
            _MARGIN: 6, # space between buttons
            _TOGGLE_POS_X: 20,
            _TOGGLE_BOTTOM_MARGIN: 16,
            _toggleBar: nil,
            _tooltipGroup: nil,
            _tooltipBg: nil,
            _tooltipText: nil,
            _mapButtons: [
                {
                    provider: gui.widgets.FlightMap.PROVIDER_OSM,
                    label: "OpenStreetMap",
                    file: "Textures/OpenStreetMap.png",
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    icon: nil,
                    hovered: false,
                    click: func(model) { model.setOpenStreetMap(); },
                },
                {
                    provider: gui.widgets.FlightMap.PROVIDER_OTM,
                    label: "OpenTopoMap",
                    file: "Textures/OpenTopoMap.png",
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    icon: nil,
                    hovered: false,
                    click: func(model) { model.setOpenTopoMap(); },
                },
            ],
            _layerButtons: [
                {
                    layer: "CENTER",
                    label: "Center on Aircraft",
                    color: [0.15, 0.15, 0.15, 1.0],
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    iconGroup: nil,
                    iconCache: nil,
                    icon: nil,
                    hovered: false,
                },
                {
                    layer: "APT",
                    label: "Airports",
                    color: canvas.Symbol.COLOR.NAVAID,
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    iconGroup: nil,
                    iconCache: nil,
                    icon: nil,
                    hovered: false,
                },
                {
                    layer: "HELI",
                    label: "Heliports",
                    color: canvas.Symbol.COLOR.HELI_LIGHT,
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    iconGroup: nil,
                    iconCache: nil,
                    icon: nil,
                    hovered: false,
                },
                {
                    layer: "SEA",
                    label: "Seaplane bases",
                    color: canvas.Symbol.COLOR.SEA_LIGHT,
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    iconGroup: nil,
                    iconCache: nil,
                    icon: nil,
                    hovered: false,
                },
                {
                    layer: "NAV",
                    label: "Nav Aids",
                    color: canvas.Symbol.COLOR.NAVAID,
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    iconGroup: nil,
                    iconCache: nil,
                    icon: nil,
                    hovered: false,
                },
                {
                    layer: "FIX",
                    label: "Fixes",
                    color: canvas.Symbol.COLOR.FIX_LIGHT,
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    iconGroup: nil,
                    iconCache: nil,
                    icon: nil,
                    hovered: false,
                },
                {
                    layer: "RTE",
                    label: "Route",
                    color: canvas.Symbol.COLOR.MAGENTA,
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    iconGroup: nil,
                    iconCache: nil,
                    icon: nil,
                    hovered: false,
                },
                {
                    layer: "WPT",
                    label: "Waypoints",
                    color: canvas.Symbol.COLOR.WPT_LIGHT,
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    iconGroup: nil,
                    iconCache: nil,
                    icon: nil,
                    hovered: false,
                },
                {
                    layer: "LABELS",
                    label: "Labels",
                    color: [0.15, 0.15, 0.15, 1.0],
                    group: nil,
                    bg: nil,
                    bevelTL: nil,
                    bevelBR: nil,
                    iconGroup: nil,
                    iconCache: nil,
                    icon: nil,
                    hovered: false,
                },
            ],
        };
    },

    #
    # Create provider and layer toggle buttons on the map.
    #
    # @param  ghost  model    FlightMap model object.
    # @param  hash   context  Canvas context on which buttons will be drawn.
    # @return void
    #
    create: func(model, context) {
        me._createProviderButtons(model, context);
        me._createLayerToggleButtons(model, context);
        me._createTooltip(context);
        me.updateLayout(model);
    },

    #
    # Reposition the bottom-left layer toggle bar when the widget is resized.
    #
    # @param  ghost  model  FlightMap model object.
    # @return void
    #
    updateLayout: func(model) {
        if (me._toggleBar == nil) {
            return;
        }

        var height = model._size[1];
        var y = height - me._BUTTON_SIZE - me._TOGGLE_BOTTOM_MARGIN;
        me._toggleBar.setTranslation(me._TOGGLE_POS_X, y);
    },

    #
    # Update pressed/unpressed visual state for provider buttons (radio behavior).
    #
    # @param  ghost  model  FlightMap model object.
    # @return void
    #
    updateProviderState: func(model) {
        var activeProvider = model.getMapProvider();
        foreach (var btn; me._mapButtons) {
            if (btn.bg != nil) {
                me._updateProviderVisual(btn, btn.provider == activeProvider);
            }
        }
    },

    #
    # Update pressed/unpressed visual state for a specific toggle button.
    #
    # @param  string  layer     Button identifier (e.g. "CENTER", "APT").
    # @param  bool    isActive  New active state.
    # @return void
    #
    updateToggleState: func(layer, isActive) {
        foreach (var btn; me._layerButtons) {
            if (btn.layer == layer and btn.bg != nil) {
                me._updateToggleVisual(btn, isActive);
                return;
            }
        }
    },

    #
    # Create shared beveled button frame (group, rounded background, and bevel edges).
    #
    # @param  hash    parent  Canvas parent group.
    # @param  string  name    Group element name.
    # @param  double  x       X offset inside parent.
    # @param  double  y       Y offset inside parent.
    # @param  hash    button  Button hash to populate with group/bg/bevelTL/bevelBR.
    # @return void
    #
    _createButtonFrame: func(parent, name, x, y, button) {
        var btnSize = me._BUTTON_SIZE;

        button.hovered = false;
        button.group = parent.createChild("group", name)
            .set("z-index", 5)
            .setTranslation(x, y);

        button.bg = button.group.createChild("path")
            .rect(0, 0, btnSize, btnSize, { "border-radius": 4 })
            .setStrokeLineWidth(1);

        button.bevelTL = button.group.createChild("path")
            .moveTo(1.5, btnSize - 2.5)
            .vertTo(1.5)
            .horizTo(btnSize - 2.5)
            .setStrokeLineWidth(1);

        button.bevelBR = button.group.createChild("path")
            .moveTo(btnSize - 1.5, 2.5)
            .vertTo(btnSize - 1.5)
            .horizTo(2.5)
            .setStrokeLineWidth(1);
    },

    #
    # Apply pressed (active) or raised (inactive) bevel shading to a button frame.
    #
    # @param  hash  button    Button hash with bg/bevelTL/bevelBR/hovered.
    # @param  bool  isActive  Whether the button is currently pressed.
    # @return void
    #
    _applyButtonFrameVisual: func(button, isActive) {
        if (isActive) {
            button.bg
                .setColorFill(button.hovered ? [0.96, 0.98, 1.0, 0.98] : [0.90, 0.93, 0.97, 0.92])
                .setColor(0.30, 0.45, 0.65, 0.95);
            button.bevelTL.setColor(0.45, 0.48, 0.55, 0.85);
            button.bevelBR.setColor(1.0, 1.0, 1.0, 0.95);
        } else {
            button.bg
                .setColorFill(button.hovered ? [0.95, 0.95, 0.95, 0.88] : [0.88, 0.88, 0.88, 0.68])
                .setColor(0.55, 0.55, 0.55, 0.80);
            button.bevelTL.setColor(1.0, 1.0, 1.0, 0.85);
            button.bevelBR.setColor(0.48, 0.48, 0.48, 0.70);
        }
    },

    #
    # Create vertical OSM/OTM provider buttons in the top-left corner.
    #
    # @param  ghost  model    FlightMap model object.
    # @param  hash   context  Canvas context.
    # @return void
    #
    _createProviderButtons: func(model, context) {
        var iconOffset = int((me._BUTTON_SIZE - me._PROVIDER_ICON_SIZE) * 0.5);
        var activeProvider = model.getMapProvider();

        forindex (var i; me._mapButtons) {
            var btn = me._mapButtons[i];
            var y = me._POS_Y + ((me._BUTTON_SIZE + me._MARGIN) * i);

            me._createButtonFrame(context, "provider-" ~ btn.provider, me._POS_X, y, btn);

            btn.icon = btn.group.createChild("image")
                .setFile(btn.file)
                .setSize(me._PROVIDER_ICON_SIZE, me._PROVIDER_ICON_SIZE)
                .setTranslation(iconOffset, iconOffset);

            me._updateProviderVisual(btn, btn.provider == activeProvider);

            (func {
                var button = btn;
                var buttonY = y;
                me._setProviderEvents(model, button, buttonY);
            })();
        }
    },

    #
    # Update visual state of a provider button.
    #
    # @param  hash  button    Provider button hash.
    # @param  bool  isActive  Whether this provider is currently active.
    # @return void
    #
    _updateProviderVisual: func(button, isActive) {
        var iconOffset = int((me._BUTTON_SIZE - me._PROVIDER_ICON_SIZE) * 0.5);
        var shift = isActive ? 1 : 0;

        me._applyButtonFrameVisual(button, isActive);

        button.icon
            .setTranslation(iconOffset + shift, iconOffset + shift)
            .setColorFill(1.0, 1.0, 1.0, isActive ? 1.0 : 0.45);
    },

    #
    # Create horizontal layer toggle buttons in the bottom-left corner.
    #
    # @param  ghost  model    FlightMap model object.
    # @param  hash   context  Canvas context.
    # @return void
    #
    _createLayerToggleButtons: func(model, context) {
        me._toggleBar = context.createChild("group", "layer-toggle-bar")
            .set("z-index", 5);

        forindex (var i; me._layerButtons) {
            var btn = me._layerButtons[i];
            var x = (me._BUTTON_SIZE + me._MARGIN) * i;

            me._createButtonFrame(me._toggleBar, "toggle-" ~ btn.layer, x, 0, btn);

            btn.iconGroup = btn.group.createChild("group");
            btn.iconCache = me._createIconCache(btn.layer);

            var isActive = btn.layer == "CENTER"
                ? model.isCenterOnAircraft()
                : model.isLayerEnabled(btn.layer);

            var initialColor = isActive
                ? btn.color
                : [0.45, 0.45, 0.45, 0.65];

            btn.icon = btn.iconCache.render(btn.iconGroup, {
                line_width: 3,
                current_color: initialColor,
            }).setScale(0.6);

            me._updateToggleVisual(btn, isActive);

            (func {
                var button = btn;
                var buttonX = x;
                me._setLayerEvents(model, button, buttonX);
            })();
        }
    },

    #
    # Create a StyleableCacheable rendered into canvas.SymbolCache32x32
    # using the same 32x32 geometry as FGData MapStructure symbols.
    #
    # @param  string  layer  Layer button identifier.
    # @return hash           StyleableCacheable instance.
    #
    _createIconCache: func(layer) {
        return canvas.StyleableCacheable.new(
            name: "LOGBOOK_BTN_" ~ layer,
            draw_func: me._getDrawIconFunc(layer),
            cache: canvas.SymbolCache32x32,
            draw_mode: canvas.SymbolCache.DRAW_CENTERED,
            relevant_keys: ["line_width", "current_color"],
        );
    },

    #
    # Get function which draws symbol of given layer name.
    #
    # @param  string  layer  Layer button identifier.
    # @return func
    #
    _getDrawIconFunc: func(layer) {
        if (layer == "CENTER") {
            return func(group) {
                var svgGroup = group.createChild("group");
                canvas.parsesvg(svgGroup, "Textures/plane-top.svg");

                var (w, h) = svgGroup.getSize();
                if (w > 0 and h > 0) {
                    var scale = 26.0 / math.max(w, h);
                    svgGroup.setScale(scale);
                }
            };
        }

        if (layer == "APT") {
            return func(group) {
                group.createChild("path")
                    .circle(14)
                    .setColor(current_color)
                    .setStrokeLineWidth(line_width);
            };
        }

        if (layer == "HELI") {
            return func(group) {
                group.createChild("path")
                    .circle(14)
                    .moveTo(-5.5, -7.5)
                    .vertTo(7.5)
                    .moveTo(5.5, -7.5)
                    .vertTo(7.5)
                    .moveTo(-5.5, 0)
                    .horizTo(5.5)
                    .setColor(current_color)
                    .setStrokeLineWidth(line_width);
            };
        }

        if (layer == "SEA") {
            return func(group) {
                group.createChild("path")
                    .circle(14)
                    .moveTo(0, -8)
                    .vertTo(7)
                    .moveTo(-5, -4)
                    .horizTo(5)
                    .moveTo(-7, 2)
                    .quadTo(0, 11, 7, 2)
                    .setColor(current_color)
                    .setStrokeLineWidth(line_width);
            };
        }

        if (layer == "NAV") {
            return func(group) {
                group.createChild("path")
                    .circle(5)
                    .setColorFill(current_color);

                group.createChild("path")
                    .moveTo(-15, 0)
                    .lineTo(-7.5, 13)
                    .lineTo(7.5, 13)
                    .lineTo(15, 0)
                    .lineTo(7.5, -13)
                    .lineTo(-7.5, -13)
                    .close()
                    .setStrokeLineWidth(line_width)
                    .setColor(current_color);
            };
        }

        if (layer == "FIX") {
            return func(group) {
                group.createChild("path")
                    .moveTo(0, -14)
                    .lineTo(12.12, 7)
                    .lineTo(-12.12, 7)
                    .close()
                    .setStrokeLineWidth(line_width)
                    .setColor(current_color);
            };
        }

        if (layer == "RTE") {
            return func(group) {
                group.createChild("path")
                    .moveTo(-12, 12)
                    .lineTo(12, -12)
                    .setStrokeLineWidth(line_width + 1)
                    .setColor(current_color);
            };
        }

        if (layer == "WPT") {
            return func(group) {
                group.createChild("path")
                    .moveTo(0, -14)
                    .lineTo(-3, -3)
                    .lineTo(-14, 0)
                    .lineTo(-3, 3)
                    .lineTo(0, 14)
                    .lineTo(3, 3)
                    .lineTo(14, 0)
                    .lineTo(3, -3)
                    .close()
                    .setStrokeLineWidth(line_width)
                    .setColor(current_color);
            };
        }

        if (layer == "LABELS") {
            return func(group) {
                group.createChild("path")
                    .moveTo(-9, 11)
                    .lineTo(0, -11)
                    .lineTo(9, 11)
                    .moveTo(-5.5, 3)
                    .horizTo(5.5)
                    .setStrokeLineWidth(line_width + 1)
                    .setColor(current_color);
            };
        }

        die('MapButtons::_getDrawIconFunc: unhandled layer ' ~ layer);
    },

    #
    # Apply pressed (active) or raised (inactive) bevel shading to a toggle button.
    #
    # @param  hash  button    Layer button hash.
    # @param  bool  isActive  Whether the layer group is currently enabled.
    # @return void
    #
    _updateToggleVisual: func(button, isActive) {
        var center = int(me._BUTTON_SIZE * 0.5);
        var shift = isActive ? 1 : 0;
        var iconColor = isActive ? button.color : [0.45, 0.45, 0.45, 0.65];

        me._applyButtonFrameVisual(button, isActive);
        button.iconGroup.setTranslation(center + shift, center + shift);

        if (button.layer == "CENTER") {
            button.icon.setColorFill(1.0, 1.0, 1.0, isActive ? 1.0 : 0.35);
            return;
        }

        var cachedElement = button.iconCache.request({
            line_width: 3,
            current_color: iconColor,
        });

        button.icon.setSourceRect(cachedElement.source, false);
    },

    #
    # Create reusable hover tooltip displayed above the layer toggle bar or next to provider buttons.
    #
    # @param  hash  parent  Canvas context group.
    # @return void
    #
    _createTooltip: func(parent) {
        me._tooltipGroup = parent.createChild("group", "layer-tooltip")
            .set("z-index", 10)
            .setVisible(false);

        me._tooltipBg = me._tooltipGroup.createChild("path")
            .setColorFill(0.12, 0.12, 0.12, 0.88)
            .setColor(0.35, 0.35, 0.35, 0.90)
            .setStrokeLineWidth(1);

        me._tooltipText = me._tooltipGroup.createChild("text")
            .setFont("LiberationFonts/LiberationSans-Regular.ttf")
            .setFontSize(12)
            .setColor(1.0, 1.0, 1.0, 1.0)
            .setAlignment("left-center")
            .setTranslation(6, 10);
    },

    #
    # Show the tooltip at the specified coordinates inside the button context.
    #
    # @param  string  label  Tooltip text.
    # @param  double  x      X position in context coordinates.
    # @param  double  y      Y position in context coordinates.
    # @return void
    #
    _showTooltip: func(label, x, y) {
        if (me._tooltipGroup == nil) {
            return;
        }

        me._tooltipText.setText(label);
        var width = me._tooltipText.getSize()[0] + 12;
        var height = 20;

        me._tooltipBg.reset()
            .rect(0, 0, width, height, {
                "border-radius": 3,
            });

        me._tooltipGroup
            .setTranslation(x, y)
            .setVisible(true);
    },

    #
    # Hide the tooltip.
    #
    # @return void
    #
    _hideTooltip: func {
        if (me._tooltipGroup != nil) {
            me._tooltipGroup.setVisible(false);
        }
    },

    #
    # Set events for a provider button (radio-style toggle).
    #
    # @param  ghost   model    FlightMap model object.
    # @param  hash    button   Provider button hash.
    # @param  double  buttonY  Y offset inside context.
    # @return void
    #
    _setProviderEvents: func(model, button, buttonY) {
        button.group.addEventListener("click", func(e) {
            e.stopPropagation();

            button.click(model);
            me.updateProviderState(model);
        });

        button.group.addEventListener("mouseenter", func(e) {
            button.hovered = true;
            me._updateProviderVisual(button, model.getMapProvider() == button.provider);

            me._showTooltip(
                button.label,
                me._POS_X + me._BUTTON_SIZE + 8,
                buttonY + int((me._BUTTON_SIZE - 20) * 0.5),
            );
        });

        button.group.addEventListener("mouseleave", func(e) {
            button.hovered = false;
            me._updateProviderVisual(button, model.getMapProvider() == button.provider);
            me._hideTooltip();
        });
    },

    #
    # Set events for a layer toggle button.
    #
    # @param  ghost   model    FlightMap model object.
    # @param  hash    button   Layer button hash.
    # @param  double  buttonX  X offset of the button inside the toggle bar.
    # @return void
    #
    _setLayerEvents: func(model, button, buttonX) {
        var getActive = func {
            return button.layer == "CENTER"
                ? model.isCenterOnAircraft()
                : model.isLayerEnabled(button.layer);
        };

        button.group.addEventListener("click", func(e) {
            e.stopPropagation();

            var nextState = !getActive();
            if (button.layer == "CENTER") {
                model.setCenterOnAircraft(nextState);
            } else {
                model.setLayerVisible(button.layer, nextState);
            }

            me._updateToggleVisual(button, nextState);
        });

        button.group.addEventListener("mouseenter", func(e) {
            button.hovered = true;
            me._updateToggleVisual(button, getActive());

            var barY = model._size[1] - me._BUTTON_SIZE - me._TOGGLE_BOTTOM_MARGIN;
            me._showTooltip(button.label, me._TOGGLE_POS_X + buttonX, barY - 26);
        });

        button.group.addEventListener("mouseleave", func(e) {
            button.hovered = false;
            me._updateToggleVisual(button, getActive());
            me._hideTooltip();
        });
    },
};
