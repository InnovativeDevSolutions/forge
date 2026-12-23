/*
 * Example custom factions. Organizations have standing with these next to
 * BLUFOR, OPFOR, Independent and Civilians. See docs/CUSTOM_FACTIONS.md.
 */
class CfgForgeFactions {
    class HarborAuthority {
        title = "Harbor Authority";
        side = "CIV";
        members[] = {"CIV_F"};
        rivals[] = {"Smugglers"};
        contracts[] = {"Delivery", "Defuse"};
    };

    // Syndikat. Pick it as the enemy in mission setup to fight them.
    class Smugglers {
        title = "Smugglers";
        side = "GUER";
        members[] = {"IND_C_F"};
    };
};
