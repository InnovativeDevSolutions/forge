/*
 * Custom factions organizations can have standing with, next to WEST, EAST,
 * GUER and CIV. Add classes here from a mod, or in a mission's own
 * CfgForgeFactions in description.ext. Both are used; the mission's class
 * wins when they share a name.
 *
 * class HarborAuthority {
 *     title = "Harbor Authority";     // shown to players
 *     side = "CIV";                   // WEST, EAST, GUER or CIV; required
 *     members[] = {"CIV_F"};          // CfgFactionClasses whose units belong
 *                                     // to it, when they fight on its side
 *     rivals[] = {"Smugglers"};       // lose standing when it's helped
 *     contracts[] = {"Delivery"};     // CfgMissions >> MissionTypes it offers
 * };
 *
 * Standings are saved under the class name, so renaming a class resets them.
 * A class called WEST, EAST, GUER or CIV changes that side's own entry
 * instead, for example its title.
 */
class CfgForgeFactions {
};
