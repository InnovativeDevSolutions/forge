/*
 * Organization standing with each faction: WEST (BLUFOR), EAST (OPFOR),
 * GUER (Independent), CIV (civilians) and any in CfgForgeFactions. Values run from -limit to limit;
 * a faction with no entry is neutral (0).
 *
 * A mission can override any value with its own CfgForgeStandings class in
 * description.ext. forge_server_org_StandingService reads the mission class
 * first and falls back to this one.
 */
class CfgForgeStandings {
    // 0 turns standing off: no changes, no effects.
    enabled = 1;
    limit = 100;

    // Tier names by lower bound. Below unfriendly is Hostile.
    class Tiers {
        unfriendly = -60;
        neutral = -20;
        friendly = 20;
        trusted = 60;
    };

    // --- Changes ---------------------------------------------------------

    // Contract outcomes. The issuer is the faction that offered the
    // contract; the target is the side it was against.
    contractSuccessIssuer = 6;
    contractSuccessTarget = -3;
    // Each of the issuer's rivals[] (CfgForgeFactions), unless it is the
    // target already.
    contractSuccessRival = -3;
    contractFailIssuer = -4;

    // Kills by a player. Killing a unit costs standing with its side;
    // civilians cost more. Destroying a building costs civilian standing.
    killUnit = -1;
    killCivilian = -10;
    destroyBuilding = -3;
    // Smaller objects (square metres of ground covered) are not buildings:
    // Arma also classes lamp posts and similar props as buildings.
    minBuildingArea = 20;

    // Every driftInterval seconds, each standing of an online player's org
    // moves driftStep toward 0.
    driftInterval = 1800;
    driftStep = 2;

    // --- Effects ---------------------------------------------------------

    // Contracts from a faction the org's standing is below this are locked.
    minContractStanding = -20;

    // Contract pay change per point of standing with the issuer: 0.0025 =
    // 25% more at +100. Uses the standing from before the contract's own
    // success bonus.
    payPerPoint = 0.0025;

    // Civilian damage fines: the share of a contract's pay lost for each
    // civilian killed and building destroyed while working on it, up to
    // maxFineShare in total.
    fineCivilianShare = 0.1;
    fineBuildingShare = 0.03;
    maxFineShare = 0.5;

    // Price change per point of standing: 0.0015 = 15% off at +100 and 15%
    // more at -100. Stores and services use the standing with their faction.
    pricePerPoint = 0.0015;
    // Stores: an object's own forge_faction variable wins over this.
    storeFaction = "CIV";
    // Fuel, repair, rearm and medical services.
    serviceFaction = "CIV";

    // Whose standing destroyed buildings cost, and tips and ambushes go by.
    // Killed civilians cost standing with their own faction.
    civilianFaction = "CIV";

    // Seconds between checks of active contracts for tips and ambushes.
    encounterInterval = 240;

    // Civilian tips: civilian standing at or above tipStanding gives this
    // chance per check of a tip about hostiles near the contract.
    tipStanding = 40;
    tipChance = 0.35;
    tipsPerContract = 2;
    tipRadius = 600;

    // Civilian ambushes: civilian standing at or below ambushStanding gives
    // this chance per check, once per contract, of armed locals attacking
    // the assigned group. They fight for the enemy side.
    ambushStanding = -40;
    ambushChance = 0.35;
    ambushUnits[] = {2, 4};
    ambushClasses[] = {"C_man_1", "C_man_polo_1_F", "C_man_polo_2_F", "C_man_polo_4_F", "C_man_shorts_2_F", "C_Man_casual_1_F"};
    // {weapon, magazine}
    ambushWeapons[] = {{"hgun_Rook40_F", "16Rnd_9x21_Mag"}, {"hgun_PDW2000_F", "30Rnd_9x21_Mag"}, {"arifle_TRG20_F", "30Rnd_556x45_Stanag"}};
    ambushDistance[] = {120, 220};
    // Ambushers are deleted this long after spawning.
    ambushLifetime = 900;
};
