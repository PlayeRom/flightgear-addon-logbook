#
# FlightMap widget - Add-on for FlightGear
#
# Written and developer by Roman Ludwicki (PlayeRom, SP-ROM)
#
# Copyright (C) 2024 Roman Ludwicki
#
# FlightMap widget is an Open Source project and it is licensed
# under the GNU Public License v3 (GPLv3)
#

#
# FlightMap widget View (MapStructure-based).
#
DefaultStyle.widgets["flight-map-view"] = {
    MOUSE_BUTTON_LEFT: 0,
    RWY_MAX_ZOOM_NM  : 10, # Show runway, taxiway, and tower layouts at <= 10 NM
    LABEL_LAYERS     : [
        "RWY",
        "RWY_SEA",
        "RWY_HELI",
        "TWR",
        "TWR_SEA",
        "TWR_HELI",
        "SEA",
        "HELI",
        "APT",
        "NDB",
        "FIX",
        "DME",
        "VOR",
        "WptLogbook",
    ],

    #
    # Constructor
    #
    # @param  hash  parent
    # @param  hash  cfg
    # @return void
    #
    new: func(parent, cfg) {
        me._root = parent.createChild("group", "flight-map-view");

        me._content = me._root.createChild("group", "clip-content")
            .set("clip-frame", Element.PARENT);

        me._textColor = me._style.getColor("fg_color");
        me._bgColor   = me._style.getColor("bg_color");

        me._map        = nil;
        me._controller = nil;

        me._isEventsSet      = false;
        me._isInitialized    = false;
        me._isDragging       = false;
        me._isAptEnabled     = true;
        me._isSeaEnabled     = false;
        me._isHeliEnabled    = false;
        me._isNavAidsEnabled = true;
        me._isFixEnabled     = false;
        me._isRteEnabled     = true;
        me._isWptEnabled     = true;
        me._isLabelsEnabled  = true;

        me._lastSize = { w: nil, h: nil };

        me._zoomLabel = nil;

        me._emptyText = nil;

        me._windBarbs  = WindBarbs.new();
        me._mapButtons = MapButtons.new();
    },

    #
    # Destructor.
    #
    # @return void
    #
    del: func {
        if (me._map != nil) {
            me._map.del();
            me._map = nil;
            me._controller = nil;
        }
    },

    #
    # Callback called when user resized the window.
    #
    # @param  ghost  model  FlightMap model.
    # @param  int    w, h   Width and height of widget.
    # @return ghost
    #
    setSize: func(model, w, h) {
        if (me._lastSize.w != w or me._lastSize.h != h) {
            me._lastSize.w = w;
            me._lastSize.h = h;

            if (!me._isInitialized) {
                me.reDrawContent(model);
            } elsif (me._map != nil) {
                me._map.setTranslation(w / 2.0, h / 2.0);
                me._updateMapRange(model, w, h);
                me._controller.updatePos(updateLayers: false);
                me._map.update();

                var track = model.getCurrentTrackItem();
                if (track != nil) {
                    me._windBarbs.draw(model, track.wind_heading, track.wind_speed);
                }

                me._mapButtons.updateLayout(model);
            } elsif (me._emptyText != nil) {
                me._emptyText.setTranslation(int(w / 2), int(h / 2));
            }
        }

        return me;
    },

    #
    # @param  ghost  model  FlightMap model
    # @return void
    #
    update: func(model) {
        me._content.set("clip", "rect(0, " ~ model._size[0] ~ ", " ~ model._size[1] ~ ", 0)");
    },

    #
    # @param  ghost  model  FlightMap model
    # @return void
    #
    reDrawContent: func(model) {
        if (me._map != nil) {
            me._map.del();
            me._map = nil;
            me._controller = nil;
        }

        me._content.removeAllChildren();
        me._emptyText = nil;
        me._zoomLabel = nil;

        if (model._trackItems == nil or model._trackItemsSize == 0) {
            me._isInitialized = false;
            me._emptyText = me._createText(
                parent   : me._content,
                x        : int(model._size[0] / 2),
                y        : int(model._size[1] / 2),
                label    : "This log doesn't contain flight data.",
                alignment: "center-center"
            );

            return;
        }

        me._isInitialized = true;

        me._addEvents(model);
        me._initMap(model);

        var hudGroup = me._content.createChild("group", "hud")
            .set("z-index", 30);

        me._windBarbs.create(hudGroup);
        me._mapButtons.create(model, hudGroup);

        me._zoomLabel = me._createText(
            parent  : hudGroup,
            x       : 20,
            y       : 25,
            label   : me._formatRangeLabel(model),
            fontSize: 14,
            font    : "LiberationFonts/LiberationSans-Regular.ttf",
            color   : [0.0, 0.0, 0.0],
        );

        me.updateMap(model);
    },

    #
    # Initialize MapStructure canvas.Map element and its layers.
    #
    # @param  ghost  model  FlightMap model.
    # @return void
    #
    _initMap: func(model) {
        me._map = me._content.createChild("map", "logbook-flight-map");
        # me._map._node.setValue("projection", "webmercator");
        # me._map._node.setValue("projection", "azimuthalequidistant");
        me._map.setController("Logbook", model);
        me._controller = me._map.getController();

        var (w, h) = model._size;
        me._map.setTranslation(w * 0.5, h * 0.5);
        me._updateMapRange(model, w, h);

        var layers = me._getLayers(model);

        forindex (var index; layers) {
            var layer = layers[index];

            me._map.addLayer(
                factory : me._getLayerFactory(layer.type_arg),
                type_arg: layer.type_arg,
                priority: index,
                visible : layer.visible,
                style   : layer['style'],
                options : layer['options'],
            );
        }
    },

    #
    # Get vector of map structure layers with order to render.
    #
    # @param  ghost  model  FlightMap model.
    # @return vector  Vector of hashes with layers.
    #
    _getLayers: func(model) {
        var isZoomInRange  = (model.getZoomRangeNm() <= me.RWY_MAX_ZOOM_NM);
        var showAptLayout  = (me._isAptEnabled  and isZoomInRange);
        var showSeaLayout  = (me._isSeaEnabled  and isZoomInRange);
        var showHeliLayout = (me._isHeliEnabled and isZoomInRange);

        return [
            # Raster overlay layers (mutually exclusive by active provider)
            {
                type_arg: gui.widgets.FlightMap.PROVIDER_OSM,
                visible : model._mapProvider == gui.widgets.FlightMap.PROVIDER_OSM,
                style   : {
                    bg_color  : [1, 1, 1, 1],
                    color_fill: [1, 1, 1, 0.7],
                },
            },
            {
                type_arg: gui.widgets.FlightMap.PROVIDER_OTM,
                visible : model._mapProvider == gui.widgets.FlightMap.PROVIDER_OTM,
                style   : {
                    bg_color  : [1, 1, 1, 1],
                    color_fill: [1, 1, 1, 0.5],
                },
            },
            # Built-in FGData symbol layers
            {
                type_arg: "TAXI",
                visible : showAptLayout,
            },
            {
                type_arg: "RWY",
                visible : showAptLayout,
                style   : {
                    show_labels: me._isLabelsEnabled,
                    text_font  : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "RWY_SEA",
                visible : showSeaLayout,
                style   : {
                    show_labels: me._isLabelsEnabled,
                    text_font  : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "RWY_HELI",
                visible : showHeliLayout,
                style   : {
                    show_labels: me._isLabelsEnabled,
                    text_font  : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "TWR",
                visible : showAptLayout,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    scale_factor: 0.6,
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "TWR_SEA",
                visible : showSeaLayout,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    scale_factor: 0.6,
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "TWR_HELI",
                visible : showHeliLayout,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    scale_factor: 0.6,
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "ILS",
                visible : me._isAptEnabled,
                style   : {
                    color_active: canvas.Symbol.COLOR.ACTIVE_LIGHT,
                    text_font: Symbol.FONT.BOLD,
                },
                options : {
                    activatable: true,
                },
            },
            {
                type_arg: "SEA",
                visible : me._isSeaEnabled and !isZoomInRange,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    color       : canvas.Symbol.COLOR.SEA_LIGHT,
                    scale_factor: 0.6,
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "HELI",
                visible : me._isHeliEnabled and !isZoomInRange,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    color       : canvas.Symbol.COLOR.HELI_LIGHT,
                    scale_factor: 0.6,
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "APT",
                visible : me._isAptEnabled and !isZoomInRange,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    scale_factor: 0.6,
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "NDB",
                visible : me._isNavAidsEnabled,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    scale_factor: 1.0,
                    text_size   : 28 * 0.6 / 1.0, # APT text size * APT scale / NDB scale
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "FIX",
                visible : me._isFixEnabled,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    color       : canvas.Symbol.COLOR.FIX_LIGHT,
                    scale_factor: 0.6,
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "DME",
                visible : me._isNavAidsEnabled,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    scale_factor: 0.6,
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            {
                type_arg: "VOR",
                visible : me._isNavAidsEnabled,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    color_active: canvas.Symbol.COLOR.ACTIVE_LIGHT,
                    scale_factor: 0.6,
                    text_font   : Symbol.FONT.BOLD,
                },
            },
            # Logbook custom layers
            {
                type_arg: "RteLogbook",
                visible : me._isRteEnabled,
                style   : {
                    line_width: 2,
                    color     : canvas.Symbol.COLOR.MAGENTA,
                },
                options : {
                    model: model,
                },
            },
            {
                type_arg: "WptLogbook",
                visible : me._isWptEnabled,
                style   : {
                    show_labels : me._isLabelsEnabled,
                    color       : canvas.Symbol.COLOR.WPT_LIGHT,
                    color_active: canvas.Symbol.COLOR.MAGENTA,
                    scale_factor: 1.0,
                    text_size   : 28 * 0.6 / 1.0,
                    text_font   : Symbol.FONT.BOLD,
                },
                options : {
                    model            : model,
                    current_wp_node  : model.getCurrentWpNodePath(),
                    max_zoom_label_nm: 80,
                },
            },
            {
                type_arg: "FltLogbook",
                visible : true,
                style   : {
                    line_width: 3,
                    color     : [0.3, 0.3, 1.0, 1.0],
                },
                options : {
                    model: model,
                },
            },
            {
                type_arg: "ApsLogbook",
                visible : true,
                style   : {
                    svg_path: 'Textures/plane-top.svg',
                },
                options : {
                    model: model,
                },
            },
        ];
    },

    #
    # Return MapStructure layer factory for given layer type
    #
    # @param  string  typeArg
    # @return hash
    #
    _getLayerFactory: func(typeArg) {
        return (typeArg == gui.widgets.FlightMap.PROVIDER_OSM or typeArg == gui.widgets.FlightMap.PROVIDER_OTM)
            ? canvas.OverlayLayer
            : canvas.SymbolLayer;
    },

    #
    # Update map position, aircraft symbol, flight track, and wind indicator
    #
    # @param  ghost  model  FlightMap model
    # @param  bool  forceUpdate
    # @return void
    #
    updateMap: func(model, forceUpdate = 0) {
        if (model._trackItems == nil or model._trackItemsSize == 0) {
            return;
        }

        if (!me._isInitialized or me._map == nil) {
            me.reDrawContent(model);
            return;
        }

        var track = model.getCurrentTrackItem();
        if (track == nil) {
            return;
        }

        me._zoomLabel.setText(me._formatRangeLabel(model));
        me._windBarbs.draw(model, track.wind_heading, track.wind_speed);
        me._mapButtons.updateToggleState("CENTER", model.isCenterOnAircraft());
        me._controller.updateTrack(track, forceUpdate);
    },

    #
    # Update active raster provider layer (OSM / OtmLogbook)
    #
    # @param  ghost  model  FlightMap model
    # @return void
    #
    updateProvider: func(model) {
        if (me._map == nil) {
            return;
        }

        me.setLayerVisible(
            gui.widgets.FlightMap.PROVIDER_OSM,
            model._mapProvider == gui.widgets.FlightMap.PROVIDER_OSM,
        );

        me.setLayerVisible(
            gui.widgets.FlightMap.PROVIDER_OTM,
            model._mapProvider == gui.widgets.FlightMap.PROVIDER_OTM,
        );

        me._mapButtons.updateProviderState(model);
    },

    #
    # Update map zoom range and refresh layers
    #
    # @param  ghost  model  FlightMap model
    # @return void
    #
    updateZoom: func(model) {
        if (me._map == nil) {
            return;
        }

        var (w, h) = model._size;
        me._updateMapRange(model, w, h);
        me._updateAirportLayers();
        me._zoomLabel.setText(me._formatRangeLabel(model));

        me._controller.updatePos(updateLayers: false);
        me._map.update();
    },

    #
    # Update visibility of airport-related layers (APT/SEA/HELI vs TAXI/RWY/TWR) based on zoom range
    #
    # @return void
    #
    _updateAirportLayers: func {
        if (me._map == nil) {
            return;
        }

        var isZoomInRange  = (me._map.getZoomRange() <= me.RWY_MAX_ZOOM_NM);
        var showAptLayout  = (me._isAptEnabled  and isZoomInRange);
        var showSeaLayout  = (me._isSeaEnabled  and isZoomInRange);
        var showHeliLayout = (me._isHeliEnabled and isZoomInRange);

        me._setLayerVisibility("APT",      me._isAptEnabled  and !isZoomInRange);
        me._setLayerVisibility("SEA",      me._isSeaEnabled  and !isZoomInRange);
        me._setLayerVisibility("HELI",     me._isHeliEnabled and !isZoomInRange);
        me._setLayerVisibility("TAXI",     showAptLayout);
        me._setLayerVisibility("RWY",      showAptLayout);
        me._setLayerVisibility("TWR",      showAptLayout);
        me._setLayerVisibility("ILS",      me._isAptEnabled);
        me._setLayerVisibility("RWY_SEA",  showSeaLayout);
        me._setLayerVisibility("TWR_SEA",  showSeaLayout);
        me._setLayerVisibility("RWY_HELI", showHeliLayout);
        me._setLayerVisibility("TWR_HELI", showHeliLayout);
    },

    #
    # Return whether a MapStructure layer group is enabled.
    #
    # @param  string  name
    # @return bool
    #
    isLayerEnabled: func(name) {
        if (name == "APT")  return me._isAptEnabled;
        if (name == "SEA")  return me._isSeaEnabled;
        if (name == "HELI") return me._isHeliEnabled;
        if (name == "NAV")  return me._isNavAidsEnabled;
        if (name == "FIX")  return me._isFixEnabled;
        if (name == "RTE")  return me._isRteEnabled;
        if (name == "WPT")  return me._isWptEnabled;
        if (name == "LABELS") return me._isLabelsEnabled;
        if (me._map == nil) return false;

        var layer = me._map.getLayer(name);
        return layer != nil and layer.getVisible();
    },

    #
    # Update layer visibility only if it changed
    #
    # @param  string  name
    # @param  bool  visible
    # @return void
    #
    _setLayerVisibility: func(name, visible) {
        var layer = me._map.getLayer(name);
        if (layer != nil and layer.getVisible() != visible) {
            layer.setVisible(visible);
            if (visible) {
                layer.update();
            }
        }
    },

    #
    # Toggle visibility of a MapStructure layer
    #
    # @param  string  name
    # @param  bool  visible
    # @return void
    #
    setLayerVisible: func(name, visible) {
        if (me._map == nil) {
            return;
        }

        if (name == "APT") {
            me._isAptEnabled = visible;
            me._updateAirportLayers();
            return;
        }

        if (name == "SEA") {
            me._isSeaEnabled = visible;
            me._updateAirportLayers();
            return;
        }

        if (name == "HELI") {
            me._isHeliEnabled = visible;
            me._updateAirportLayers();
            return;
        }

        if (name == "NAV") {
            me._isNavAidsEnabled = visible;
            me._setLayerVisibility("VOR", visible);
            me._setLayerVisibility("DME", visible);
            me._setLayerVisibility("NDB", visible);
            return;
        }

        if (name == "FIX") {
            me._isFixEnabled = visible;
            me._setLayerVisibility("FIX", visible);
            return;
        }

        if (name == "RTE") {
            me._isRteEnabled = visible;
            me._setLayerVisibility("RteLogbook", visible);
            return;
        }

        if (name == "WPT") {
            me._isWptEnabled = visible;
            me._setLayerVisibility("WptLogbook", visible);
            return;
        }

        if (name == "LABELS") {
            me._isLabelsEnabled = visible;
            me._updateLabelsVisibility();
            return;
        }

        var layer = me._map.getLayer(name);
        if (layer != nil) {
            layer.setVisible(visible);
            if (visible) {
                layer.update();
            }
        }
    },

    #
    # Apply current show_labels state to all label-capable layers without re-querying NavDB.
    #
    # @return void
    #
    _updateLabelsVisibility: func {
        if (me._map == nil) {
            return;
        }

        foreach (var name; me.LABEL_LAYERS) {
            var layer = me._map.getLayer(name);
            if (layer == nil) {
                continue;
            }

            layer.style.show_labels = me._isLabelsEnabled;

            if (!layer.getVisible()) {
                continue;
            }

            foreach (var symbol; layer.list) {
                symbol.draw();
            }
        }
    },

    #
    # Recalculate screenRange and query range in NM to cover entire widget.
    #
    # @param  ghost  model  FlightMap model
    # @param  double  w
    # @param  double  h
    # @return void
    #
    _updateMapRange: func(model, w, h) {
        if (me._map == nil) {
            return;
        }

        var zoomNm = model.getZoomRangeNm();
        var refRadius = math.max(1.0, h / 2.0);
        var cornerPx = math.sqrt((w * w + h * h) / 4.0) * 1.05;
        var searchRangeNm = (cornerPx / refRadius) * zoomNm;

        me._map.setScreenRange(cornerPx);
        me._map.setRange(searchRangeNm);
        me._map.setZoomRange(zoomNm);
    },

    #
    # Format zoom/range label text.
    #
    # @param  ghost  model  FlightMap model.
    # @return string
    #
    _formatRangeLabel: func(model) {
        return sprintf("Range %g NM", model.getZoomRangeNm());
    },

    #
    # Add mouse events to map view (click on track, drag to pan, wheel to zoom).
    #
    # @param  ghost  model  FlightMap model.
    # @return void
    #
    _addEvents: func(model) {
        if (me._isEventsSet) {
            # Events should be added only once, otherwise they will be called multiple times
            return;
        }

        me._isEventsSet = true;

        me._content.addEventListener("click", func(e) {
            if (me._isDragging or me._map == nil or model._trackItemsSize == 0) {
                return;
            }

            var position = me._findClosestTrackPosition(model, e.localX, e.localY);
            if (position != nil) {
                model.setTrackPosition(position);
                model._updatePosition();
            }
        });

        me._content.addEventListener("dblclick", func(e) {
            model.setCenterOnAircraft(true);
        });

        me._content.addEventListener("drag", func(e) {
            if (e.button != me.MOUSE_BUTTON_LEFT or me._controller == nil) {
                return;
            }

            var dx = -e.deltaX;
            var dy = -e.deltaY;
            if (dx == 0 and dy == 0) {
                return;
            }

            me._isDragging = true;
            if (model._centerOnAircraft) {
                model._centerOnAircraft = false;
                me._mapButtons.updateToggleState("CENTER", false);
            }
            me._controller.panByPixels(dx, dy);
        });

        var finishDrag = func(e) {
            if (e.button != me.MOUSE_BUTTON_LEFT) {
                return;
            }

            if (me._isDragging) {
                me._isDragging = false;
                if (me._map != nil) {
                    me._map.update();
                }
            }
        };

        me._content.addEventListener("dragend", finishDrag);
        me._content.addEventListener("mouseup", finishDrag);

        # Zoom map by scroll wheel
        me._content.addEventListener("wheel", func(e) {
            if (me._map == nil) {
                return;
            }

            var targetIdx = model.getZoomLevel();
            if (e.deltaY > 0) {
                targetIdx -= 1; # zoom in
            } elsif (e.deltaY < 0) {
                targetIdx += 1; # zoom out
            }

            var maxIdx = size(gui.widgets.FlightMap.ZOOM_LEVELS) - 1;
            if (targetIdx < 0 or targetIdx > maxIdx or targetIdx == model.getZoomLevel()) {
                return;
            }

            if (!model.isCenterOnAircraft() and me._controller != nil) {
                var oldZoomNm = model.getZoomRangeNm();
                var newZoomNm = gui.widgets.FlightMap.ZOOM_LEVELS[targetIdx];
                var scaleRatio = newZoomNm / oldZoomNm;

                var (w, h) = model._size;
                var offX = e.localX - (w / 2.0);
                var offY = e.localY - (h / 2.0);

                var panFactor = 1.0 - scaleRatio;
                me._controller.panByPixels(offX * panFactor, offY * panFactor);
            }

            model.setZoomIndex(targetIdx);
            model._updateZoom();
        });
    },

    #
    # Find index of the track item closest to the clicked pixel coordinates.
    #
    # @param  ghost  model  FlightMap model.
    # @param  double  localX
    # @param  double  localY
    # @return int|nil
    #
    _findClosestTrackPosition: func(model, localX, localY) {
        var mapPos = me._map.getPosCoord();
        var rangeNm = me._map.getRange();
        var screenRange = me._map.getScreenRange();
        if (mapPos == nil or rangeNm == nil or screenRange == nil or screenRange <= 0) {
            return nil;
        }

        var (w, h) = model._size;
        var dx = localX - (w / 2.0);
        var dy = localY - (h / 2.0);

        var screenResM = (rangeNm * globals.NM2M) / screenRange;
        var distM = math.sqrt(dx * dx + dy * dy) * screenResM;
        var course = geo.normdeg(math.atan2(dx, -dy) * globals.R2D + (me._map.getHdg() or 0));

        var clickCoord = geo.Coord.new(mapPos);
        clickCoord.apply_course_distance(course, distM);

        var maxDistM = 50.0 * screenResM; # ignore clicks further than 50 px
        var minDistM = nil;
        var bestPos = nil;
        var ptCoord = geo.Coord.new();

        forindex (var i; model._trackItems) {
            var item = model._trackItems[i];
            ptCoord.set_latlon(item.lat, item.lon);
            var d = clickCoord.distance_to(ptCoord);
            if (d < maxDistM and (minDistM == nil or d < minDistM)) {
                minDistM = d;
                bestPos = i;
            }
        }

        return bestPos;
    },

    #
    # @param  hash  parent
    # @param  int  x, y
    # @param  string  label
    # @param  string  alignment
    # @param  int  fontSize
    # @param  string  font  Font file name
    # @param  vector|nil  color  Text color
    # @return ghost  Text element
    #
    _createText: func(
        parent,
        x,
        y,
        label,
        alignment = "left-baseline",
        fontSize = 12,
        font = "LiberationFonts/LiberationMono-Regular.ttf",
        color = nil,
    ) {
        return parent.createChild("text")
            .setTranslation(x, y)
            .setText(label)
            .setAlignment(alignment)
            .setFontSize(fontSize)
            .setFont(font)
            .setColor(color == nil ? me._textColor : color)
            .setColorFill(me._bgColor);
    },
};
