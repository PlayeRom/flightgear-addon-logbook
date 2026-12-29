#
# Logbook - Add-on for FlightGear
#
# Written and developer by Roman Ludwicki (PlayeRom, SP-ROM)
#
# Copyright (C) 2026 Roman Ludwicki
#
# Logbook is an Open Source project and it is licensed
# under the GNU Public License v3 (GPLv3)
#

var M2026_12_29_21_15_CreateFlightPlansTables = {
    #
    # Constructor.
    #
    # @return hash
    #
    new: func {
        return {
            parents : [
                M2026_12_29_21_15_CreateFlightPlansTables,
                MigrationBase.new(),
            ],
        };
    },

    #
    # Run the migrations.
    #
    # @return void
    #
    up: func {
        me._createFlightPlansTable();
        me._createFlightPlanWaypointsTable();
        me._addFlightPlanColumnsToTrackers();
    },

    #
    # Create a `flight_plans` table in the database.
    #
    # @return void
    #
    _createFlightPlansTable: func {
        var columns = [
            { name: "id",         type: "INTEGER PRIMARY KEY" },
            { name: "logbook_id", type: "INTEGER" },
        ];

        me.createTable(Storage.TABLE_FLIGHT_PLANS, columns);
        me.createIndex("idx_flight_plans_logbook_id", Storage.TABLE_FLIGHT_PLANS, "logbook_id");
    },

    #
    # Create a `flight_plan_waypoints` table in the database.
    #
    # @return void
    #
    _createFlightPlanWaypointsTable: func {
        var columns = [
            { name: "id",              type: "INTEGER PRIMARY KEY" },
            { name: "flight_plan_id",  type: "INTEGER" },
            { name: "seq",             type: "INTEGER" },
            { name: "ident",           type: "TEXT" },
            { name: "lat",             type: "REAL" },
            { name: "lon",             type: "REAL" },
            { name: "alt_cstr",        type: "REAL" },
            { name: "alt_cstr_type",   type: "TEXT" },
            { name: "speed_cstr",      type: "REAL" },
            { name: "speed_cstr_type", type: "TEXT" },
            { name: "wp_type",         type: "TEXT" },
            { name: "wp_role",         type: "TEXT" },
        ];

        me.createTable(Storage.TABLE_FLIGHT_PLAN_WAYPOINTS, columns);
        me.createIndex("idx_flight_plan_waypoints_plan_id", Storage.TABLE_FLIGHT_PLAN_WAYPOINTS, "flight_plan_id");
    },

    #
    # Add `flight_plan_id` and `current_wp` columns to `trackers` table.
    #
    # @return void
    #
    _addFlightPlanColumnsToTrackers: func {
        me.addColumnToTable(Storage.TABLE_TRACKERS, "flight_plan_id", "INTEGER", "NULL");
        me.addColumnToTable(Storage.TABLE_TRACKERS, "current_wp", "INTEGER", "NULL");
    },
};
