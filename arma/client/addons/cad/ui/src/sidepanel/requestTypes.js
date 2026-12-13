// Support request types the player can send (9-line MEDEVAC, fire support...).
// Each has a label, a default priority and the form fields to fill in.
window.cadSidepanelRequestTypes = [
    {
        id: "medevac_9line",
        label: "9-Line MEDEVAC",
        defaultPriority: "emergency",
        fields: [
            {
                id: "pickup_location",
                label: "Line 1 Pickup Location",
                type: "text",
                defaultFromGroupPosition: true,
            },
            {
                id: "radio_freq",
                label: "Line 2 Radio / Call Sign",
                type: "text",
            },
            {
                id: "precedence",
                label: "Line 3 Precedence",
                type: "select",
                options: [
                    "urgent",
                    "urgent_surgical",
                    "priority",
                    "routine",
                    "convenience",
                ],
            },
            {
                id: "special_equipment",
                label: "Line 4 Special Equipment",
                type: "select",
                options: ["none", "hoist", "extraction", "ventilator"],
            },
            {
                id: "patient_type",
                label: "Line 5 Patient Type",
                type: "select",
                options: ["litter", "ambulatory", "mixed"],
            },
            {
                id: "security",
                label: "Line 6 Security",
                type: "select",
                options: ["secure", "possible_enemy", "enemy_in_area", "hot"],
            },
            {
                id: "marking",
                label: "Line 7 Marking",
                type: "select",
                options: ["panels", "smoke", "ir", "none", "other"],
            },
            {
                id: "patient_nationality",
                label: "Line 8 Patient Nationality",
                type: "select",
                options: ["coalition", "civilian", "enemy", "epw", "mixed"],
            },
            {
                id: "terrain",
                label: "Line 9 Terrain",
                type: "select",
                options: ["flat", "restricted", "slope", "rooftop", "wooded"],
            },
        ],
    },
    {
        id: "ace_lace",
        label: "ACE/LACE",
        defaultPriority: "routine",
        fields: [
            { id: "ammo", label: "Ammo", type: "textarea" },
            { id: "casualties", label: "Casualties", type: "textarea" },
            { id: "equipment", label: "Equipment", type: "textarea" },
            { id: "notes", label: "Notes", type: "textarea" },
        ],
    },
    {
        id: "fire_support",
        label: "Fire Support",
        defaultPriority: "priority",
        fields: [
            {
                id: "target_location",
                label: "Target Location",
                type: "text",
                defaultFromGroupPosition: true,
            },
            {
                id: "target_description",
                label: "Target Description",
                type: "textarea",
            },
            {
                id: "requested_effect",
                label: "Requested Effect",
                type: "select",
                options: ["suppress", "destroy", "illum", "smoke", "screen"],
            },
            { id: "ordnance", label: "Requested Ordnance", type: "text" },
            {
                id: "danger_close",
                label: "Danger Close",
                type: "select",
                options: ["no", "yes"],
            },
            { id: "remarks", label: "Remarks", type: "textarea" },
        ],
    },
    {
        id: "air_support",
        label: "Air Support",
        defaultPriority: "priority",
        fields: [
            {
                id: "target_location",
                label: "Target Location",
                type: "text",
                defaultFromGroupPosition: true,
            },
            {
                id: "target_description",
                label: "Target Description",
                type: "textarea",
            },
            {
                id: "target_marking",
                label: "Target Marking",
                type: "select",
                options: ["smoke", "ir", "laser", "grid", "visual"],
            },
            {
                id: "requested_effect",
                label: "Requested Effect",
                type: "select",
                options: [
                    "show_of_force",
                    "escort",
                    "suppress",
                    "destroy",
                    "recon",
                ],
            },
            { id: "remarks", label: "Remarks", type: "textarea" },
        ],
    },
    {
        id: "logreq",
        label: "LOGREQ",
        defaultPriority: "priority",
        fields: [
            {
                id: "category",
                label: "Category",
                type: "select",
                options: [
                    "ammo",
                    "medical",
                    "fuel",
                    "repair",
                    "vehicle",
                    "equipment",
                    "weapons",
                    "mixed",
                ],
            },
            {
                id: "delivery_method",
                label: "Delivery Method",
                type: "select",
                options: ["ground", "airdrop", "pickup", "dispatch_discretion"],
            },
            {
                id: "delivery_location",
                label: "Delivery Location",
                type: "text",
                defaultFromGroupPosition: true,
            },
            {
                id: "requested_items",
                label: "Requested Items",
                type: "textarea",
            },
            {
                id: "quantity",
                label: "Quantity / Package",
                type: "text",
            },
            {
                id: "remarks",
                label: "Remarks",
                type: "textarea",
            },
        ],
    },
];
