#
# FltLogbook (Logbook Flight Track) Layer Controller.
#
# Retrieves recorded flight track points from the FlightMap widget model
# and provides viewport-clipped, LOD-decimated path data to FLT.symbol.
#

var FltLogbookController = {
    parents: [SymbolLayer.Controller],
    name: 'FltLogbook',

    #
    # Constructor.
    #
    # @param  hash  layer  SymbolLayer instance.
    # @return hash
    #
    new: func(layer) {
        var m = {
            parents: [FltLogbookController],
            layer: layer,
            listeners: [],
            _model: [],
            _lastTrackSize: 0,
            _lastTrackItems: nil,
            _lastDrawnPoint: nil,
            _lastOutsidePoint: nil,
            _wasInsideView: false,
            _lastMapLat: -999,
            _lastMapLon: -999,
            _lastRange: -1,
            _latSpan: 0,
            _lonSpan: 0,
            _minStepLat: 0,
            _minStepLon: 0,
        };

        m.addVisibilityListener();

        return m;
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

    #
    # Reset internal track and viewport cache so the next update rebuilds the path.
    #
    # @return void
    #
    resetCache: func {
        me._lastTrackSize = 0;
        me._lastTrackItems = nil;
        me._lastRange = -1;
    },

    #
    # Build full clipped/LOD-decimated path data or incremental points to append
    # for FLT.symbol.
    #
    # @return hash  Hash with 'mode' ('full' or 'append') and path data.
    #
    updatePathData: func {
        var flightModel = me.layer.options.model;
        if (flightModel == nil) {
            return {
                mode: 'full',
                cmds: [],
                coords: [],
            };
        }

        var trackItems = flightModel._trackItems;
        var total = trackItems != nil ? size(trackItems) : 0;
        if (total == 0) {
            me._lastTrackSize = 0;
            me._lastTrackItems = trackItems;
            return {
                mode: 'full',
                cmds: [],
                coords: [],
            };
        }

        var map = me.layer.map;
        var rangeNM = map.getRange();
        if (rangeNM == nil or rangeNM <= 0) {
            return {
                mode: 'append',
                points: [],
            };
        }

        var mapLat = map.getLat();
        var mapLon = map.getLon();
        if (mapLat == nil or mapLon == nil) {
            return {
                mode: 'append',
                points: [],
            };
        }

        var rangeDeg = rangeNM / 60.0;
        var isNewTrack = (me._lastTrackItems != trackItems or total < me._lastTrackSize);

        if (isNewTrack or me._hasViewDrifted(mapLat, mapLon, rangeNM, rangeDeg)) {
            me._lastTrackItems = trackItems;
            me._lastTrackSize = total;
            me._updateViewBounds(mapLat, mapLon, rangeNM, rangeDeg);
            return me._buildVisiblePath(trackItems, total);
        }

        if (total > me._lastTrackSize) {
            var newPoints = subvec(trackItems, me._lastTrackSize);
            me._lastTrackSize = total;
            return me._buildAppendPath(newPoints);
        }

        return {
            mode: 'append',
            points: [],
        };
    },

    #
    # Check whether the map center or zoom range changed enough to require a full path rebuild.
    #
    # @param  double  mapLat    Current map center latitude in degrees.
    # @param  double  mapLon    Current map center longitude in degrees.
    # @param  double  rangeNM   Current map range in nautical miles.
    # @param  double  rangeDeg  Current map range in degrees of latitude.
    # @return bool
    #
    _hasViewDrifted: func(mapLat, mapLon, rangeNM, rangeDeg) {
        if (me._lastRange <= 0 or rangeNM != me._lastRange) {
            return true;
        }

        var latDrift = math.abs(mapLat - me._lastMapLat);
        var lonDrift = math.abs(geo.normdeg180(mapLon - me._lastMapLon));

        return latDrift > rangeDeg * 0.5 or lonDrift > me._lonSpan * 0.25;
    },

    #
    # Recalculate buffered viewport bounds and zoom-dependent LOD step thresholds.
    #
    # @param  double  mapLat    Current map center latitude in degrees.
    # @param  double  mapLon    Current map center longitude in degrees.
    # @param  double  rangeNM   Current map range in nautical miles.
    # @param  double  rangeDeg  Current map range in degrees of latitude.
    # @return void
    #
    _updateViewBounds: func(mapLat, mapLon, rangeNM, rangeDeg) {
        var margin = 2.0;
        var maxAbsLat = math.min(math.abs(mapLat) + rangeDeg * margin, 85.0);
        var cosEdge = math.max(math.cos(maxAbsLat * globals.D2R), 0.05);

        me._lastMapLat = mapLat;
        me._lastMapLon = mapLon;
        me._lastRange = rangeNM;
        me._latSpan = rangeDeg * margin;
        me._lonSpan = math.min(me._latSpan / cosEdge, 180.0);

        me._minStepLat = rangeDeg / 150.0;
        me._minStepLon = me._minStepLat / cosEdge;
    },

    #
    # Return true if the given track point lies within the buffered map viewport.
    #
    # @param  hash  point  Track item hash with 'lat' and 'lon'.
    # @return bool
    #
    _isPointInView: func(point) {
        if (math.abs(point.lat - me._lastMapLat) > me._latSpan) {
            return false;
        }

        var dLon = math.abs(geo.normdeg180(point.lon - me._lastMapLon));
        return dLon <= me._lonSpan;
    },

    #
    # Return true if the point is separated from the last drawn point by at least the LOD step.
    #
    # @param  hash  point  Track item hash with 'lat' and 'lon'.
    # @return bool
    #
    _passesLodStep: func(point) {
        if (me._lastDrawnPoint == nil) {
            return true;
        }

        if (math.abs(point.lat - me._lastDrawnPoint.lat) >= me._minStepLat) {
            return true;
        }

        var dLon = math.abs(geo.normdeg180(point.lon - me._lastDrawnPoint.lon));
        return dLon >= me._minStepLon;
    },

    #
    # Build the full clipped and LOD-decimated path arrays for the current viewport.
    #
    # @param  vector  trackItems  Vector of track point hashes.
    # @param  int     total       Number of elements in trackItems.
    # @return hash                Hash with mode 'full', cmds, and coords vectors.
    #
    _buildVisiblePath: func(trackItems, total) {
        var cmds = [];
        var coords = [];

        me._lastDrawnPoint = nil;
        me._lastOutsidePoint = nil;
        me._wasInsideView = false;

        var addCmd = func(cmd, point) {
            append(cmds, cmd);
            append(coords, "N" ~ point.lat, "E" ~ point.lon);
        };

        for (var i = 0; i < total; i += 1) {
            var isLast = (i == total - 1);
            me._processVisiblePoint(trackItems[i], isLast, addCmd);
        }

        return {
            mode: 'full',
            cmds: cmds,
            coords: coords,
        };
    },

    #
    # Filter newly appended track points against the current viewport and LOD step.
    #
    # @param  vector  newPoints  Newly added track point hashes.
    # @return hash               Hash with mode 'append' and points vector.
    #
    _buildAppendPath: func(newPoints) {
        var pointsToAppend = [];

        var addPoint = func(cmd, point) {
            append(pointsToAppend, {
                cmd: cmd,
                lat: point.lat,
                lon: point.lon,
            });
        };

        foreach (var point; newPoints) {
            me._processVisiblePoint(point, false, addPoint);
        }

        return {
            mode: 'append',
            points: pointsToAppend,
        };
    },

    #
    # Process a single track point against viewport bounds and LOD step, emitting move/line commands.
    #
    # @param  hash  point      Track item hash with 'lat' and 'lon'.
    # @param  bool  forceDraw  If true, bypass the LOD step check when inside the viewport.
    # @param  func  addFn      Callback invoked as addFn(cmd, point) for each emitted vertex.
    # @return void
    #
    _processVisiblePoint: func(point, forceDraw, addFn) {
        if (me._isPointInView(point)) {
            if (!me._wasInsideView) {
                if (me._lastOutsidePoint == nil) {
                    addFn(canvas.Path.VG_MOVE_TO, point);
                } else {
                    addFn(canvas.Path.VG_MOVE_TO, me._lastOutsidePoint);
                    addFn(canvas.Path.VG_LINE_TO, point);
                }
                me._wasInsideView = true;
                me._lastDrawnPoint = point;
                me._lastOutsidePoint = nil;
            } elsif (forceDraw or me._passesLodStep(point)) {
                addFn(canvas.Path.VG_LINE_TO, point);
                me._lastDrawnPoint = point;
            }
        } else {
            if (me._wasInsideView) {
                addFn(canvas.Path.VG_LINE_TO, point);
                me._wasInsideView = false;
                me._lastDrawnPoint = point;
            }
            me._lastOutsidePoint = point;
        }
    },
};

SymbolLayer.Controller.add(FltLogbookController.name, FltLogbookController);

SymbolLayer.add(FltLogbookController.name, {
    parents: [SingleSymbolLayer],
    type: 'FLT', # FLT.symbol from FGData
    df_controller: FltLogbookController,
    df_priority: nil,
    df_options: {
        model: nil,
    },
});
