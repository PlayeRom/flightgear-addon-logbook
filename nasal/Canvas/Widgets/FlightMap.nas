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
# FlightMap widget Model
#
gui.widgets.FlightMap = {
    #
    # Constants
    #
    ZOOM_LEVELS: [
        0.25,
        0.5,
        1,
        2,
        5,
        10,
        20,
        30,
        50,
        80,
        120,
        200,
        320,
        480,
    ],
    DEFAULT_ZOOM_INDEX: 6, # 20 NM

    PROVIDER_OSM: 'OSM',
    PROVIDER_OTM: 'OtmLogbook',

    #
    # Constructor
    #
    # @param  hash  parent
    # @param  hash|nil  style
    # @param  hash|nil  cfg
    # @return ghost
    #
    new: func(parent, style = nil, cfg = nil) {
        if (style == nil) {
            style = canvas.style;
        }

        cfg = Config.new(cfg);
        var obj = gui.Widget.new(gui.widgets.FlightMap, cfg);
        obj._focus_policy = obj.NoFocus;
        obj._setView(style.createWidget(parent, "flight-map-view", cfg));

        obj._mapProvider = gui.widgets.FlightMap.PROVIDER_OSM;
        obj._centerOnAircraft = true;

        # Vector of hashes with flight data
        obj._trackItems = [];
        obj._trackItemsSize = 0;

        # Hash mapping flight_plan_id to ordered vector of waypoint rows
        obj._flightPlans = {};

        # Property node used by FGData WPT.symbol / WPT.scontroller to highlight active waypoint
        obj._currentWpNodePath = cfg.get('current_wp_node');
        obj._currentWpNode = obj._currentWpNodePath != nil
            ? props.globals.getNode(obj._currentWpNodePath, true)
            : nil;
            
        if (obj._currentWpNode != nil) {
            obj._currentWpNode.setIntValue(-1);
        }

        obj._zoomIndex = gui.widgets.FlightMap.DEFAULT_ZOOM_INDEX;

        # Current index of obj._trackItems
        obj._position = 0;

        # Callback function called when this widget changes the aircraft's position
        obj._callbackPos     = nil;
        obj._objCallbackPos  = nil;

        # Callback function called when this widget changes the map zoom
        obj._callbackZoom    = nil;
        obj._objCallbackZoom = nil;

        # A mode where new track points are added live.
        obj._isLiveUpdateMode = false;

        return obj;
    },

    #
    # Destructor
    #
    # @return void
    #
    del: func {
        me._view.del();
    },

    #
    # Use OpenStreetMap tiles
    #
    # @return void
    #
    setOpenStreetMap: func {
        me._mapProvider = gui.widgets.FlightMap.PROVIDER_OSM;
        me._view.updateProvider(me);
    },

    #
    # Use OpenTopoMap tiles
    #
    # @return void
    #
    setOpenTopoMap: func {
        me._mapProvider = gui.widgets.FlightMap.PROVIDER_OTM;
        me._view.updateProvider(me);
    },

    #
    # Get active raster map provider layer name
    #
    # @return string
    #
    getMapProvider: func {
        return me._mapProvider;
    },

    #
    # Enable or disable centering the map on the aircraft track position
    #
    # @param  bool  value
    # @return ghost
    #
    setCenterOnAircraft: func(value) {
        me._centerOnAircraft = value;
        if (value) {
            me._view.updateMap(me);
        }

        return me;
    },

    #
    # @return bool
    #
    isCenterOnAircraft: func {
        return me._centerOnAircraft;
    },

    #
    # Set visibility of a MapStructure layer by name
    #
    # @param  string  name
    # @param  bool  visible
    # @return ghost
    #
    setLayerVisible: func(name, visible) {
        me._view.setLayerVisible(name, visible);
        return me;
    },

    #
    # Return whether a MapStructure layer group is enabled.
    #
    # @param  string  name
    # @return bool
    #
    isLayerEnabled: func(name) {
        return me._view.isLayerEnabled(name);
    },

    #
    # Set track items
    #
    # @param  vector  trackItems  Vector of hashes with flight data:
    #     [
    #          {
    #               lat         : double,
    #               lon         : double,
    #               heading_true: double,
    #               wind_heading: double,
    #               wind_speed  : double,
    #          },
    #          ... etc.
    #     ]
    # @param  bool  withResetPosition
    # @return ghost
    #
    setTrackItems: func(trackItems, withResetPosition = true) {
        if (withResetPosition) {
            me._zoomIndex = gui.widgets.FlightMap.DEFAULT_ZOOM_INDEX;
            me._position = 0;
            me._centerOnAircraft = true;
        }

        me._trackItems     = trackItems[:]; # copy vector instead of reference
        me._trackItemsSize = size(me._trackItems);

        return me;
    },

    #
    # Set saved flight plans grouped by flight_plan_id.
    #
    # @param  hash|nil  flightPlans
    # @return ghost
    #
    setFlightPlans: func(flightPlans) {
        me._flightPlans = flightPlans == nil ? {} : flightPlans;
        return me;
    },

    #
    # Get flight_plan_id for the currently selected track item.
    #
    # @return int|nil
    #
    getCurrentFlightPlanId: func {
        var track = me.getCurrentTrackItem();
        if (track == nil or !contains(track, 'flight_plan_id') or track.flight_plan_id == nil) {
            return nil;
        }

        return int(track.flight_plan_id);
    },

    #
    # Get ordered waypoints vector for the currently selected track item.
    #
    # @return vector|nil
    #
    getCurrentFlightPlanWaypoints: func {
        var planId = me.getCurrentFlightPlanId();
        if (planId == nil or !contains(me._flightPlans, planId)) {
            return nil;
        }

        return me._flightPlans[planId];
    },

    #
    # Get property path used by WPT.symbol / WPT.scontroller for active waypoint highlight.
    #
    # @return string
    #
    getCurrentWpNodePath: func {
        return me._currentWpNodePath;
    },

    #
    # Update active waypoint index property for WPT.symbol / WPT.scontroller.
    #
    # @param  hash|nil  track
    # @return void
    #
    syncCurrentWpNode: func(track) {
        if (me._currentWpNode == nil) {
            return;
        }

        var currentWp = -1;
        if (track != nil
            and contains(track, 'current_wp')
            and track.current_wp != nil
        ) {
            currentWp = int(track.current_wp);
        }

        if (me._currentWpNode.getValue() != currentWp) {
            me._currentWpNode.setIntValue(currentWp);
        }
    },

    #
    # Append one track item
    #
    # @param  hash  trackItem  Hash with flight data:
    #     {
    #          lat         : double,
    #          lon         : double,
    #          heading_true: double,
    #          wind_heading: double,
    #          wind_speed  : double,
    #     },
    # @return ghost
    #
    appendTrackItem: func(trackItem) {
        append(me._trackItems, trackItem);
        me._trackItemsSize = size(me._trackItems);

        return me;
    },

    #
    # Soft redraw map and layers
    #
    # @param  bool  forceSetTile
    # @return void
    #
    softUpdateView: func(forceSetTile = false) {
        me._view.updateMap(me, forceSetTile);
    },

    #
    # Hard redraw whole widget
    #
    # @return void
    #
    hardUpdateView: func {
        me._view.reDrawContent(me);
    },

    #
    # Set to true if the flight path should be updated live
    #
    # @param  bool  value
    # @return void
    #
    setLiveUpdateMode: func(value) {
        me._isLiveUpdateMode = value;
    },

    #
    # Get last index of me._trackItems vector
    #
    # @return int
    #
    getTrackLastIndex: func {
        return me._trackItemsSize - 1;
    },

    #
    # @return int
    #
    getTrackItemsSize: func {
        return me._trackItemsSize;
    },

    #
    # Get track item from current position
    #
    # @return hash|nil
    #
    getCurrentTrackItem: func {
        if (me._trackItemsSize == 0) {
            return nil;
        }

        return me.getTrackItemByPosition(me._position);
    },

    #
    # Get track item from given position
    #
    # @return hash
    #
    getTrackItemByPosition: func(position) {
        return me._trackItems[position];
    },

    #
    # Zoom in the map and redraw it
    #
    # @return ghost
    #
    zoomIn: func {
        me.setZoomIndex(me._zoomIndex - 1);
        return me;
    },

    #
    # Zoom out the map and redraw it
    #
    # @return ghost
    #
    zoomOut: func {
        me.setZoomIndex(me._zoomIndex + 1);
        return me;
    },

    #
    # Set zoom level by discrete index in ZOOM_LEVELS.
    #
    # @param  int  idx
    # @return bool  True if zoom index changed.
    #
    setZoomIndex: func(idx) {
        var maxIdx = size(gui.widgets.FlightMap.ZOOM_LEVELS) - 1;
        var clamped = math.clamp(idx, 0, maxIdx);
        if (clamped == me._zoomIndex) {
            return false;
        }

        me._zoomIndex = clamped;
        me._view.updateZoom(me);

        return true;
    },

    #
    # @return bool
    #
    canZoomIn: func {
        return me._zoomIndex > 0;
    },

    #
    # @return bool
    #
    canZoomOut: func {
        return me._zoomIndex < size(gui.widgets.FlightMap.ZOOM_LEVELS) - 1;
    },

    #
    # Get current zoom range in NM.
    #
    # @return double
    #
    getZoomRangeNm: func {
        return gui.widgets.FlightMap.ZOOM_LEVELS[me._zoomIndex];
    },

    #
    # Get current zoom level (index).
    #
    # @return int
    #
    getZoomLevel: func {
        return me._zoomIndex;
    },

    #
    # Move aircraft position to the first point and redraw the map
    #
    # @return ghost
    #
    goStartTrack: func {
        me._position = 0;
        me._view.updateMap(me);

        return me;
    },

    #
    # Move aircraft position to the last point and redraw the map
    #
    # @return ghost
    #
    goEndTrack: func {
        me._position = me.getTrackLastIndex();
        me._view.updateMap(me);

        return me;
    },

    #
    # Move the aircraft position forward by the specified interval and redraw the map
    #
    # @param  int  interval
    # @return ghost
    #
    goNextTrack: func(interval = 1) {
        me._position += interval;
        me._protectMaxPosition();
        me._view.updateMap(me);

        return me;
    },

    #
    # Move the aircraft position backward by the specified interval and redraw the map
    #
    # @param  int  interval
    # @return ghost
    #
    goPrevTrack: func(interval = 1) {
        me._position -= interval;

        me._protectMinPosition();

        me._view.updateMap(me);

        return me;
    },

    #
    # Set new position of track
    #
    # @param  int  position
    # @return ghost
    #
    setTrackPosition: func(position) {
        me._position = position;

        me._protectMinPosition();
        me._protectMaxPosition();

        me._view.updateMap(me);

        return me;
    },

    #
    # Get current index position
    #
    # @return int  Index position of me._trackItems vector.
    #
    getTrackPosition: func {
        return me._position;
    },

    #
    # Prevents exceeding the minimum value of the position
    #
    # @return void
    #
    _protectMinPosition: func {
        if (me._position < 0) {
            me._position = 0;
        }
    },

    #
    # Prevents exceeding the maximum value of the position
    #
    # @return void
    #
    _protectMaxPosition: func {
        var lastRowsIndex = me.getTrackLastIndex();
        if (me._position > lastRowsIndex) {
            me._position = lastRowsIndex;
        }
    },

    #
    # Set callback function for position update
    #
    # @param  func|nil  callback  Callback function, if nil then callback will be disabled.
    # @param  hash|nil  objCallback  Class as owner of callback function.
    # @return ghost
    #
    setUpdatePositionCallback: func(callback, objCallback = nil) {
        me._callbackPos = callback;
        me._objCallbackPos = objCallback;

        return me;
    },

    #
    # Call the callback that the widget itself updated the aircraft's position
    #
    # @return void
    #
    _updatePosition: func {
        if (me._callbackPos != nil) {
            call(me._callbackPos, [me._position], me._objCallbackPos);
        }
    },

    #
    # Set callback function for zoom update
    #
    # @param  func|nil  callback  Callback function, if nil then callback will be disabled.
    # @param  hash|nil  objCallback  Class as owner of callback function.
    # @return ghost
    #
    setUpdateZoomCallback: func(callback, objCallback = nil) {
        me._callbackZoom = callback;
        me._objCallbackZoom = objCallback;

        return me;
    },

    #
    # Call the callback that the widget itself updated the zoom of map
    #
    # @return void
    #
    _updateZoom: func {
        if (me._callbackZoom != nil) {
            call(me._callbackZoom, [], me._objCallbackZoom);
        }
    },
};
