/*
 * Organization headquarters: offices that organizations buy, and the rooms
 * they add to them. Bought in the organization app on the tablet.
 *
 * A mission can override any value, or add locations and rooms, with its own
 * CfgForgeHeadquarters class in description.ext. Only the values it lists
 * change. An organization keeps what it bought when a location, floor or room
 * is removed here.
 */
class CfgForgeHeadquarters {
    // 1 turns headquarters on. Off for now: an office can be bought, but not
    // yet entered, and rooms have no effect yet.
    enabled = 0;

    // Gives the default organization an office without rooms: a class name
    // from Locations and a floor. Nobody else can buy that floor then.
    defaultOrgLocation = "";
    defaultOrgFloor = 0;

    // Each floor is one office. An organization can have one office.
    class Locations {
        class georgetown {
            title = "Georgetown Tower";
            description = "Offices in the tallest building in town, with the helideck on the roof.";
            // Shown in the app: a .jpg or .paa, twice as wide as high, from
            // the mission or from a mod that every player loads. A .png does
            // not work.
            image = "forge\forge_client\addons\org\data\hq\georgetown.jpg";
            // Maps with this building; empty for every map.
            worlds[] = {"Tanoa"};
            floors[] = {11, 9, 7, 5};
            price = 150000;
            // Organization reputation needed. Buying does not use it up.
            reputation = 0;
            // Rooms on offer here; empty for all of them.
            rooms[] = {};
            // 0 hides it.
            enabled = 1;
        };
    };

    // Rooms, in the order the app shows them. needs[] lists rooms that must
    // be bought first, needsRooms how many rooms of any kind.
    class Upgrades {
        class operations {
            title = "Operations room";
            description = "The dispatch map on a big screen, and one more contract on offer.";
            image = "forge\forge_client\addons\org\data\hq\operations.jpg";
            price = 100000;
            reputation = 10;
            needs[] = {};
            needsRooms = 0;
            enabled = 1;
        };
        class conference: operations {
            title = "Conference room";
            description = "Better contract pay after a briefing.";
            image = "forge\forge_client\addons\org\data\hq\conference.jpg";
            price = 75000;
        };
        class armory: operations {
            title = "Armory";
            description = "Bigger lockers and a quartermaster with the store.";
            image = "forge\forge_client\addons\org\data\hq\armory.jpg";
            price = 125000;
            reputation = 20;
        };
        class medical: operations {
            title = "Medical bay";
            description = "Respawn here and heal at half price.";
            image = "forge\forge_client\addons\org\data\hq\medical.jpg";
            price = 100000;
            reputation = 20;
        };
        class garage: operations {
            title = "Garage";
            description = "Ground vehicles, more storage and cheaper service.";
            image = "forge\forge_client\addons\org\data\hq\garage.jpg";
            price = 150000;
            reputation = 30;
        };
        class second_floor: operations {
            title = "Second floor";
            description = "The leader's office and room for more.";
            image = "forge\forge_client\addons\org\data\hq\second_floor.jpg";
            price = 200000;
            reputation = 40;
            needsRooms = 2;
        };
        class server_room: operations {
            title = "Server room";
            description = "More tips from civilians and fewer ambushes.";
            image = "forge\forge_client\addons\org\data\hq\server_room.jpg";
            price = 175000;
            reputation = 60;
            needs[] = {"second_floor"};
        };
        class security: operations {
            title = "Security office";
            description = "Live cameras and key cards for members.";
            image = "forge\forge_client\addons\org\data\hq\security.jpg";
            price = 125000;
            reputation = 60;
            needs[] = {"second_floor"};
        };
        class helideck: operations {
            title = "Helideck";
            description = "Helicopters from the roof and cheaper transport.";
            image = "forge\forge_client\addons\org\data\hq\helideck.jpg";
            price = 300000;
            reputation = 100;
            needs[] = {"garage", "second_floor"};
        };
    };
};
