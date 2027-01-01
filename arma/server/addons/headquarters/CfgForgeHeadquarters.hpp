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
    // 1 turns headquarters on. Off for now: rooms only furnish the office.
    enabled = 0;

    // Gives the default organization an office without rooms: a class name
    // from Locations and a floor. Nobody else can buy that floor then.
    defaultOrgLocation = "";
    defaultOrgFloor = 0;

    // What an organization gets back for its office and rooms when it sells
    // them, and for its old office when it trades it in for another one, in
    // percent of today's prices. 0 turns selling and trading in off. The
    // office that defaultOrgLocation gave away is worth nothing.
    resalePercent = 50;

    // Each floor is one office. An organization can have one office.
    class Locations {
        class georgetown {
            title = "Georgetown Tower";
            description = "Offices in the tallest building in town.";
            // Shown in the app: a .jpg or .paa, twice as wide as high, from
            // the mission or from a mod that every player loads. A .png does
            // not work.
            image = "forge\forge_client\addons\org\data\hq\georgetown.jpg";
            // The entrance, on a screen in the security office.
            entranceImage = "forge\forge_client\addons\org\data\hq\georgetown_entrance.jpg";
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

            // Going inside. Needs the Forge Headquarters mod on the server
            // and every client; without it the office can only be bought.
            // The interior from CfgForgeInteriors, and the building with its
            // place on the map.
            interior = "tower_office";
            building = "Land_MultistoryBuilding_04_F";
            position[] = {5756, 10444};
            // In the building: the middle of the interior, {right, forward,
            // up}, how far it is turned, and how much higher or lower each
            // floor of floors[] is.
            origin[] = {2.35, 2.35, 3.2};
            direction = 0;
            floorHeights[] = {7, 0, -7, -14};
            // Where the elevator is on the street: {right, forward, up, and
            // the way you look when you come out}.
            entrance[] = {-11, -2, -36, 270};
        };
        class seafront: georgetown {
            title = "Seafront Tower";
            description = "Offices in the red and white tower by the water, with a view over the bay.";
            image = "forge\forge_client\addons\org\data\hq\seafront.jpg";
            entranceImage = "forge\forge_client\addons\org\data\hq\seafront_entrance.jpg";
            floors[] = {11, 9, 7, 5, 3};
            price = 125000;
            building = "Land_MultistoryBuilding_03_F";
            position[] = {5686.5, 10573.6};
            origin[] = {0.2, 2.6, -0.2};
            floorHeights[] = {17.2, 8.6, 0, -8.6, -17.2};
            entrance[] = {0, -14.2, -26, 180};
        };
        class harbor: georgetown {
            title = "Harbor Block";
            description = "Large offices by the water. All rooms are on one floor; the entrance is under the canopy at the front.";
            image = "forge\forge_client\addons\org\data\hq\harbor.jpg";
            entranceImage = "forge\forge_client\addons\org\data\hq\harbor_entrance.jpg";
            floors[] = {7, 6, 5, 4, 3};
            price = 200000;
            interior = "large_office";
            building = "Land_MultistoryBuilding_01_F";
            position[] = {5683.9, 10623.5};
            origin[] = {3.15, 0, 0.8};
            floorHeights[] = {10.8, 5.4, 0, -5.4, -10.8};
            entrance[] = {-17.6, 6.8, -21, 270};

            // What a room is called here when that differs from Upgrades:
            // title, description, image.
            class RoomTexts {
                class operations { image = "forge\forge_client\addons\org\data\hq\harbor_operations.jpg"; };
                class conference { image = "forge\forge_client\addons\org\data\hq\harbor_conference.jpg"; };
                class armory { image = "forge\forge_client\addons\org\data\hq\harbor_armory.jpg"; };
                class medical { image = "forge\forge_client\addons\org\data\hq\harbor_medical.jpg"; };
                class server_room { image = "forge\forge_client\addons\org\data\hq\harbor_server_room.jpg"; };
                class security { image = "forge\forge_client\addons\org\data\hq\harbor_security.jpg"; };
                class second_floor {
                    title = "Office wing";
                    description = "The leader's office, more offices, desks and a coffee bar.";
                    image = "forge\forge_client\addons\org\data\hq\harbor_second_floor.jpg";
                };
            };
        };
        class hillside: harbor {
            title = "Hillside Offices";
            description = "A small office building above the road, with a long office on each floor.";
            image = "forge\forge_client\addons\org\data\hq\hillside.jpg";
            entranceImage = "forge\forge_client\addons\org\data\hq\hillside_entrance.jpg";
            floors[] = {4, 3, 2};
            price = 90000;
            interior = "long_office";
            building = "Land_Offices_01_V1_F";
            position[] = {5894.5, 10251.6};
            origin[] = {-2, -1.6, 0.75};
            floorHeights[] = {3.9, 0, -3.95};
            entrance[] = {10, -11, -7.38, 180};

            class RoomTexts: RoomTexts {
                class operations { image = "forge\forge_client\addons\org\data\hq\hillside_operations.jpg"; };
                class conference { image = "forge\forge_client\addons\org\data\hq\hillside_conference.jpg"; };
                class armory { image = "forge\forge_client\addons\org\data\hq\hillside_armory.jpg"; };
                class medical { image = "forge\forge_client\addons\org\data\hq\hillside_medical.jpg"; };
                class server_room { image = "forge\forge_client\addons\org\data\hq\hillside_server_room.jpg"; };
                class security { image = "forge\forge_client\addons\org\data\hq\hillside_security.jpg"; };
                class second_floor: second_floor { image = "forge\forge_client\addons\org\data\hq\hillside_second_floor.jpg"; };
            };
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
            enabled = 0; // nothing to use yet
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
            enabled = 0; // nothing to use yet
            image = "forge\forge_client\addons\org\data\hq\helideck.jpg";
            price = 300000;
            reputation = 100;
            needs[] = {"garage", "second_floor"};
        };
    };
};
