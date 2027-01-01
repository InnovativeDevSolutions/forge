(function () {
    const OrgPortal = (window.OrgPortal = window.OrgPortal || {});
    const { portalData, session } = OrgPortal.data;

    // A room can have another name or picture in each building.
    function withTexts(rooms, place) {
        return rooms.map((room) => ({
            ...room,
            ...(place.roomTexts || {})[room.id],
        }));
    }

    class OrgPortalGetters {
        formatVehicleType(type) {
            if (!type) {
                return "";
            }

            return type.charAt(0).toUpperCase() + type.slice(1);
        }

        formatAssetType(type) {
            if (!type) {
                return "";
            }

            return type.charAt(0).toUpperCase() + type.slice(1);
        }

        formatDisplayName(value) {
            if (!value) {
                return "";
            }

            return String(value)
                .trim()
                .split(/\s+/)
                .map((part) => {
                    if (!part) {
                        return "";
                    }

                    return (
                        part.charAt(0).toUpperCase() +
                        part.slice(1).toLowerCase()
                    );
                })
                .join(" ");
        }

        getAssetReadiness() {
            const fleet = OrgPortal.store
                ? OrgPortal.store.getFleet()
                : portalData.fleet;
            if (fleet.length === 0) {
                return null;
            }

            const total = fleet.reduce(
                (sum, unit) => sum + (100 - parseInt(unit.damage, 10)),
                0,
            );
            return Math.round(total / fleet.length);
        }

        getNormalizedRole() {
            return String(session.role || "")
                .trim()
                .toUpperCase();
        }

        isDefaultOrg() {
            return (
                portalData.org.isDefault === true ||
                String(portalData.org.tag || "")
                    .trim()
                    .toUpperCase() === "DEFAULT"
            );
        }

        isOrgOwner() {
            const ownerUid = String(
                portalData.org.ownerUid || portalData.org.owner || "",
            )
                .trim()
                .toLowerCase();
            const actorUid = String(session.actorUid || "")
                .trim()
                .toLowerCase();

            if (ownerUid && actorUid) {
                return actorUid === ownerUid;
            }

            return (
                String(session.actorName || "")
                    .trim()
                    .toLowerCase() ===
                String(portalData.org.owner || "")
                    .trim()
                    .toLowerCase()
            );
        }

        isSessionCeo() {
            return session.ceo === true;
        }

        isOrgLeaderOrCeo() {
            return (
                this.isOrgOwner() ||
                this.getNormalizedRole() === "LEADER" ||
                (this.isDefaultOrg() && this.isSessionCeo())
            );
        }

        canManageMembers() {
            return this.isOrgLeaderOrCeo();
        }

        canManageTreasury() {
            return this.isOrgLeaderOrCeo();
        }

        canDisbandOrg() {
            return this.isOrgOwner() && !this.isDefaultOrg();
        }

        canLeaveOrg() {
            return !this.isDefaultOrg() && !this.isOrgOwner();
        }

        // The server sends a headquarters record only when they are turned on.
        hasHeadquarters() {
            return Boolean(OrgPortal.store.getHeadquarters().status);
        }

        // The office, or null without one.
        getOffice() {
            const office = OrgPortal.store.getHeadquarters().office;
            return office && office.title ? office : null;
        }

        getOfficeLabel() {
            const office = this.getOffice();
            return office ? `${office.title}, floor ${office.floor}` : "None";
        }

        // The rooms of the office: those its building offers, and those that
        // were bought before that changed. Without an office, every room.
        getRooms() {
            const rooms = OrgPortal.store.getHeadquarters().upgrades || [];
            const office = this.getOffice();
            return office
                ? withTexts(
                      rooms.filter((room) => room.offered || room.owned),
                      office,
                  )
                : rooms;
        }

        // The rooms at a location, whether or not the office is there.
        getRoomsAt(location) {
            const rooms = OrgPortal.store.getHeadquarters().upgrades || [];
            return withTexts(
                rooms.filter(
                    (room) =>
                        !location.rooms.length ||
                        location.rooms.includes(room.id),
                ),
                location,
            );
        }

        // What the office is worth: credit (office and rooms together), rooms
        // (the rooms' part) and dropped (the ids of the rooms it pays out).
        // With a location, when it is traded in for an office there. Null when
        // it can't be sold.
        getResale(location) {
            const resale = location
                ? location.tradeIn
                : OrgPortal.store.getHeadquarters().resale;
            return resale && "credit" in resale ? resale : null;
        }

        getLocations() {
            return OrgPortal.store.getHeadquarters().locations || [];
        }

        // Why a location or room can't be bought yet, or "" when it can. The
        // server checks the same things.
        getPurchaseBlock(entry, isRoom) {
            const rooms = this.getRooms();
            if (isRoom) {
                if (!this.getOffice()) {
                    return "Needs an office";
                }
                const missing = (entry.needs || [])
                    .map(
                        (id) =>
                            rooms.find((room) => room.id === id) || {
                                title: id,
                            },
                    )
                    .filter((room) => !room.owned)
                    .map((room) => room.title.toLowerCase());
                if (missing.length) {
                    return `Needs the ${missing.join(" and the ")}`;
                }
                const owned = rooms.filter((room) => room.owned).length;
                if (owned < (entry.needsRooms || 0)) {
                    return `Needs ${entry.needsRooms} other rooms, you have ${owned}`;
                }
            }
            const reputation = OrgPortal.store.getReputation() || 0;
            if (reputation < (entry.reputation || 0)) {
                return `Needs ${entry.reputation} reputation, you have ${reputation}`;
            }
            const short = (entry.price || 0) - OrgPortal.store.getFunds();
            if (short > 0) {
                return `$${Math.ceil(short).toLocaleString("en-US")} short`;
            }
            return "";
        }

        getMemberName(member) {
            if (member && typeof member === "object") {
                return String(member.name || "");
            }

            return String(member || "");
        }

        getMemberUid(member) {
            if (member && typeof member === "object") {
                return String(member.uid || "");
            }

            return "";
        }

        getOwner() {
            const uid = String(portalData.org.ownerUid || "").trim();
            const name = String(portalData.org.owner || "").trim();
            if (!uid || uid.toLowerCase() === "server") {
                return null;
            }
            return { uid, name: name || "Unknown Owner" };
        }

        // A member or the owner, by UID: someone who can be paid.
        findRecipient(members, uid) {
            const owner = this.getOwner();
            return [...(owner ? [owner] : []), ...(members || [])].find(
                (entry) => this.getMemberUid(entry) === String(uid),
            );
        }

        // Payroll pays members plus the owner.
        getPayrollRecipientCount(members) {
            return (members || []).length + (this.getOwner() ? 1 : 0);
        }

        isCurrentMember(member) {
            const memberUid = this.getMemberUid(member).trim().toLowerCase();
            const actorUid = String(session.actorUid || "")
                .trim()
                .toLowerCase();

            if (memberUid && actorUid) {
                return memberUid === actorUid;
            }

            return (
                this.getMemberName(member).trim().toLowerCase() ===
                String(session.actorName || "")
                    .trim()
                    .toLowerCase()
            );
        }
    }

    OrgPortal.getters = new OrgPortalGetters();
})();
