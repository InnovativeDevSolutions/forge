(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});

    const defaultSession = {
        actorName: "",
        actorUid: "",
        approval: "Field Access",
        orgId: "",
        orgName: "",
        orgLeader: false,
        defaultOrgCeo: false,
        canUseOrgFunds: false,
    };

    const defaultStoreConfig = {
        budget: 50000,
        creditLine: 0,
        availability: "In-Stock",
        moduleState: "Preview",
        searchTags: [
            "Optic",
            "Muzzle",
            "Grenade",
            "Launcher",
            "Medikit",
            "Radio",
        ],
        paymentSources: [
            {
                id: "cash",
                label: "Cash",
                balance: 0,
                enabled: false,
                detail: "Use on-hand cash carried by the player.",
            },
            {
                id: "bank",
                label: "Bank",
                balance: 0,
                enabled: false,
                detail: "Charge the player bank account.",
            },
            {
                id: "org_funds",
                label: "Org Funds",
                balance: 0,
                enabled: false,
                detail: "Only organization leaders or the default-org CEO can use treasury funds.",
            },
            {
                id: "credit_line",
                label: "Credit Line",
                balance: 0,
                enabled: false,
                detail: "No approved credit line is assigned to this member.",
            },
        ],
        defaultPaymentSource: "cash",
    };

    function cloneValue(value) {
        return JSON.parse(JSON.stringify(value));
    }

    function replaceObject(target, source) {
        Object.keys(target).forEach((key) => delete target[key]);
        Object.assign(target, cloneValue(source));
    }

    const catalog = {
        // "image" is a base-game picture, so every server can show it.
        categoryCards: [
            {
                id: "uniforms",
                label: "Uniforms",
                copy: "Combat, field and civilian clothing",
                image: "a3\\characters_f\\data\\ui\\icon_U_B_CombatUniform_mcam_CA.paa",
            },
            {
                id: "headgear",
                label: "Headgear",
                copy: "Helmets, caps and headsets",
                image: "a3\\characters_f\\data\\ui\\icon_H_HelmetB_CA.paa",
            },
            {
                id: "facewear",
                label: "Facewear",
                copy: "Glasses, goggles and masks",
                image: "a3\\characters_f\\data\\ui\\icon_g_combat_CA.paa",
            },
            {
                id: "vests",
                label: "Vests",
                copy: "Plate carriers, rigs and belts",
                image: "a3\\characters_f\\data\\ui\\icon_V_PlateCarrier1_blk_ca.paa",
            },
            {
                id: "backpacks",
                label: "Backpacks",
                copy: "Assault packs and carryalls",
                image: "a3\\characters_f\\data\\ui\\icon_B_AssaultPack_CA.paa",
            },
            {
                id: "attachments",
                label: "Attachments",
                copy: "Optics, muzzles and rails",
                image: "a3\\weapons_f\\Data\\UI\\gear_acco_hamr_CA.paa",
            },
            {
                id: "weapons",
                label: "Weapons",
                copy: "Rifles, launchers and handguns",
                image: "a3\\weapons_f\\Rifles\\MX\\data\\UI\\gear_mx_rifle_X_CA.paa",
            },
            {
                id: "ammo",
                label: "Ammo",
                copy: "Magazines, grenades and explosives",
                image: "a3\\weapons_f\\MagazineProxies\\data\\UI\\icon_30Rnd_65x39_caseless_mag_ca.paa",
            },
            {
                id: "misc",
                label: "Misc",
                copy: "Medical, tools and electronics",
                image: "a3\\weapons_f\\Items\\data\\UI\\gear_medikit_CA.paa",
            },
            {
                id: "vehicles",
                label: "Vehicles",
                copy: "Ground, air and naval",
                image: "a3\\editorpreviews_f\\Data\\CfgVehicles\\B_MRAP_01_F.jpg",
            },
            {
                id: "units",
                label: "Units",
                copy: "Personnel for hire",
                image: "a3\\editorpreviews_f\\Data\\CfgVehicles\\B_Soldier_F.jpg",
            },
        ],
        vehicleCards: [
            {
                id: "cars",
                label: "Cars",
                copy: "Trucks, MRAPs and light vehicles",
                image: "a3\\editorpreviews_f\\Data\\CfgVehicles\\C_Offroad_01_F.jpg",
            },
            {
                id: "armor",
                label: "Armor",
                copy: "Tanks, APCs and artillery",
                image: "a3\\editorpreviews_f\\Data\\CfgVehicles\\B_MBT_01_cannon_F.jpg",
            },
            {
                id: "helis",
                label: "Helicopters",
                copy: "Transport and attack",
                image: "a3\\editorpreviews_f\\Data\\CfgVehicles\\B_Heli_Transport_01_F.jpg",
            },
            {
                id: "planes",
                label: "Planes",
                copy: "Fixed-wing aircraft",
                image: "a3\\editorpreviews_f\\Data\\CfgVehicles\\B_Plane_CAS_01_DynamicLoadout_F.jpg",
            },
            {
                id: "naval",
                label: "Naval",
                copy: "Boats and submersibles",
                image: "a3\\editorpreviews_f\\Data\\CfgVehicles\\B_Boat_Armed_01_minigun_F.jpg",
            },
            {
                id: "other",
                label: "Other",
                copy: "Drones and special vehicles",
                image: "a3\\editorpreviews_f\\Data\\CfgVehicles\\B_UAV_01_F.jpg",
            },
        ],
        weaponCards: [
            {
                id: "primary",
                label: "Primary",
                copy: "Rifles, machine guns and SMGs",
                image: "a3\\weapons_f\\Rifles\\MX\\data\\UI\\gear_mx_rifle_X_CA.paa",
            },
            {
                id: "secondary",
                label: "Secondary",
                copy: "Launchers",
                image: "a3\\weapons_f\\Launchers\\NLAW\\Data\\UI\\gear_nlaw_ca.paa",
            },
            {
                id: "handgun",
                label: "Handgun",
                copy: "Pistols and sidearms",
                image: "a3\\weapons_f\\Pistols\\P07\\data\\UI\\gear_p07_x_ca.paa",
            },
        ],
        previewItems: {
            uniforms: [],
            headgear: [],
            facewear: [],
            vests: [],
            backpacks: [],
            attachments: [],
            ammo: [],
            misc: [],
            primary: [],
            secondary: [],
            handgun: [],
            cars: [],
            armor: [],
            helis: [],
            planes: [],
            naval: [],
            other: [],
            units: [],
        },
    };

    // Every category that holds items, in the order search loads them.
    // "group" is the card a slot or class sits under.
    const departments = catalog.categoryCards.flatMap((card) => {
        const children = {
            weapons: catalog.weaponCards,
            vehicles: catalog.vehicleCards,
        }[card.id];

        return children
            ? children.map((child) => ({
                  id: child.id,
                  label: child.label,
                  group: card.id,
              }))
            : [{ id: card.id, label: card.label, group: "" }];
    });

    StorefrontApp.data = {
        catalog,
        departments,
        session: Object.assign({}, defaultSession),
        storeConfig: Object.assign({}, defaultStoreConfig),
        applyHydratePayload(payload) {
            replaceObject(
                this.session,
                Object.assign({}, defaultSession, payload?.session || {}),
            );
            replaceObject(
                this.storeConfig,
                Object.assign(
                    {},
                    defaultStoreConfig,
                    payload?.storeConfig || {},
                ),
            );
        },
    };
})();
