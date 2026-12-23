(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const CATALOG_PAGE_SIZE = 24;

    function getSelectionKey(state) {
        return (
            state.selectedWeaponSlot ||
            state.selectedVehicleSlot ||
            state.selectedCategory
        );
    }

    function getQueryTerms(query) {
        return String(query || "")
            .toLowerCase()
            .split(/\s+/)
            .filter(Boolean);
    }

    // How well an item fits the search: 0 is best, -1 is no match. Every
    // word has to appear, in any order.
    function rankMatch(item, terms) {
        if (terms.length === 0) {
            return 0;
        }

        const hasAll = (text) => terms.every((term) => text.includes(term));
        if (item.searchName.startsWith(terms.join(" "))) {
            return 0;
        }
        if (hasAll(item.searchName)) {
            return 1;
        }

        const kind = `${item.searchName} ${item.searchKind}`;
        if (hasAll(kind)) {
            return 2;
        }
        return hasAll(`${kind} ${item.searchDetail}`) ? 3 : -1;
    }

    function parsePrice(value) {
        const parsed = Number(String(value || "0").replace(/[^0-9.-]+/g, ""));
        return Number.isFinite(parsed) ? parsed : 0;
    }

    function formatCurrency(value) {
        return `$${Number(value || 0).toLocaleString()}`;
    }

    function formatTitle(value) {
        const normalizedValue = String(value || "")
            .trim()
            .toLowerCase();
        if (["items", "misc"].includes(normalizedValue)) {
            return "Misc";
        }

        return String(value || "")
            .replace(/[-_]+/g, " ")
            .split(/\s+/)
            .filter(Boolean)
            .map(
                (part) =>
                    part.charAt(0).toUpperCase() + part.slice(1).toLowerCase(),
            )
            .join(" ");
    }

    function getStoreState(store) {
        return {
            view: store.getView(),
            selectedCategory: store.getSelectedCategory(),
            selectedWeaponSlot: store.getSelectedWeaponSlot(),
            selectedVehicleSlot: store.getSelectedVehicleSlot(),
            selectedPaymentSource: store.getSelectedPaymentSource(),
            cartOpen: store.getCartOpen(),
            searchQuery: store.getSearchQuery(),
            cartItems: store.getCartItems(),
            catalogItemsByKey: store.getCatalogItemsByKey(),
            catalogRequestKey: store.getCatalogRequestKey(),
            catalogQueue: store.getCatalogQueue(),
            catalogFailedKeys: store.getCatalogFailedKeys(),
            typeFilter: store.getTypeFilter(),
            affordableOnly: store.getAffordableOnly(),
            sortOrder: store.getSortOrder(),
            configVersion: store.getConfigVersion(),
            catalogPage: store.getCatalogPage(),
            isCheckingOut: store.getIsCheckingOut(),
        };
    }

    function hasActiveFilters(state) {
        return Boolean(
            state.searchQuery || state.typeFilter || state.affordableOnly,
        );
    }

    // Items show inside a department, and from any page while searching.
    function isShowingItems(state) {
        return state.view === "items" || hasActiveFilters(state);
    }

    // "all", a group ("weapons", "vehicles") or a single category.
    function getSelectedDepartment(state) {
        return state.view === "categories" ? "all" : getSelectionKey(state);
    }

    function getScopeKeys(state) {
        const selected = getSelectedDepartment(state);
        return StorefrontApp.data.departments
            .filter(
                (department) =>
                    selected === "all" ||
                    department.id === selected ||
                    department.group === selected,
            )
            .map((department) => department.id);
    }

    function getItemCount(state, keys) {
        const loaded = keys.filter((key) => state.catalogItemsByKey[key]);
        if (loaded.length === 0) {
            return null;
        }

        const seen = new Set();
        loaded.forEach((key) =>
            state.catalogItemsByKey[key]
                .filter(createItemTest(state))
                .forEach((item) => seen.add(item.code)),
        );
        return seen.size;
    }

    // The sidebar's department links. A search lists every department with
    // its number of matches; browsing lists the slots or classes of the open
    // group, because the strip above already has the rest.
    function getDepartmentLinks(state) {
        const { catalog, departments } = StorefrontApp.data;
        const selected = getSelectedDepartment(state);
        const isSearching = state.view === "categories" || state.searchQuery;
        const openGroup =
            departments.find((department) => department.id === selected)
                ?.group || selected;

        const childLinks = (groupId) =>
            departments
                .filter((department) => department.group === groupId)
                .map((department) => ({
                    id: department.id,
                    label: department.label,
                    isChild: true,
                    isActive: department.id === selected,
                    count: getItemCount(state, [department.id]),
                }));
        const groupLink = (card) => ({
            id: card.id,
            label: card.label,
            isActive: card.id === selected,
            count: getItemCount(
                state,
                departments
                    .filter(
                        (department) =>
                            department.id === card.id ||
                            department.group === card.id,
                    )
                    .map((department) => department.id),
            ),
        });

        if (!isSearching) {
            const children = childLinks(openGroup);
            const card = catalog.categoryCards.find(
                (entry) => entry.id === openGroup,
            );
            return children.length > 0 && card
                ? [
                      Object.assign(groupLink(card), {
                          label: `All ${card.label.toLowerCase()}`,
                      }),
                      ...children,
                  ]
                : [];
        }

        return [
            {
                id: "all",
                label: "All departments",
                isActive: selected === "all",
                count: null,
            },
            ...catalog.categoryCards.flatMap((card) => [
                groupLink(card),
                ...(card.id === openGroup ? childLinks(card.id) : []),
            ]),
        ];
    }

    function getScopeItems(state) {
        const seen = new Set();
        return getScopeKeys(state)
            .flatMap((key) => state.catalogItemsByKey[key] || [])
            .filter((item) => {
                if (seen.has(item.code)) {
                    return false;
                }
                seen.add(item.code);
                return true;
            });
    }

    // The item types in the open department, with how many items each has.
    function getTypeOptions(state) {
        const counts = new Map();
        if (isShowingItems(state)) {
            getScopeItems(state)
                .filter(createItemTest(state))
                .forEach((item) =>
                    counts.set(item.type, (counts.get(item.type) || 0) + 1),
                );
        }
        if (state.typeFilter && !counts.has(state.typeFilter)) {
            counts.set(state.typeFilter, 0);
        }
        counts.delete("");
        return Array.from(counts, ([type, count]) => ({
            type,
            count,
            label: formatType(type),
        })).sort((a, b) => a.label.localeCompare(b.label));
    }

    // "FirstAidKit" -> "First Aid Kit"
    function formatType(type) {
        return String(type || "").replace(/([a-z])([A-Z])/g, "$1 $2");
    }

    function getCatalogProgress(state) {
        const keys = getScopeKeys(state);
        return {
            total: keys.length,
            pending: keys.filter(
                (key) =>
                    key === state.catalogRequestKey ||
                    state.catalogQueue.includes(key),
            ).length,
            failed: keys.filter((key) => state.catalogFailedKeys.includes(key))
                .length,
        };
    }

    // The department's own label: "Helicopters", not its id "helis".
    function getSelectionLabel(state) {
        const { catalog } = StorefrontApp.data;
        const selected = getSelectedDepartment(state);
        const card = [
            ...catalog.categoryCards,
            ...catalog.weaponCards,
            ...catalog.vehicleCards,
        ].find((entry) => entry.id === selected);
        return card ? card.label : formatTitle(selected);
    }

    function getStoreHeader(state) {
        if (state.searchQuery) {
            return { title: `Results for "${state.searchQuery}"` };
        }
        if (state.view === "categories") {
            return {
                title: hasActiveFilters(state)
                    ? "All departments"
                    : "Shop by department",
            };
        }
        return { title: getSelectionLabel(state) };
    }

    function getStoreBreadcrumbs(state) {
        const items = [{ id: "categories", label: "All departments" }];

        if (state.view !== "items") {
            if (state.view === "weapons") {
                items.push({ id: "weapons", label: "Weapons" });
            }
            if (state.view === "vehicles") {
                items.push({ id: "vehicles", label: "Vehicles" });
            }
            if (hasActiveFilters(state)) {
                items.push({ id: "search", label: "Search Results" });
            }
            return items;
        }

        if (state.view === "items") {
            if (state.selectedWeaponSlot) {
                items.push({ id: "weapons", label: "Weapons" });
                items.push({
                    id: "weapon-slot",
                    label: getSelectionLabel(state),
                });
                return items;
            }

            if (state.selectedVehicleSlot) {
                items.push({ id: "vehicles", label: "Vehicles" });
                items.push({
                    id: "vehicle-slot",
                    label: getSelectionLabel(state),
                });
                return items;
            }

            if (state.selectedCategory) {
                items.push({
                    id: "category",
                    label: getSelectionLabel(state),
                });
            }
        }

        return items;
    }

    // Whether an item is within the selected payment source and matches the
    // search. `ranks`, when given, receives how well each item matches.
    function createItemTest(state, ranks) {
        const terms = getQueryTerms(state.searchQuery);
        const paymentSource = getPaymentSourceById(
            StorefrontApp.data.storeConfig,
            state.selectedPaymentSource,
        );
        const budget = Number(paymentSource?.balance || 0);

        return (item) => {
            if (state.affordableOnly && item.priceValue > budget) {
                return false;
            }
            const rank = rankMatch(item, terms);
            if (ranks) {
                ranks.set(item, rank);
            }
            return rank >= 0;
        };
    }

    function getVisibleItems(state) {
        const ranks = new Map();
        const matches = createItemTest(state, ranks);
        const items = getScopeItems(state).filter(
            (item) =>
                (!state.typeFilter || item.type === state.typeFilter) &&
                matches(item),
        );

        const byName = (a, b) =>
            a.searchName < b.searchName
                ? -1
                : a.searchName > b.searchName
                  ? 1
                  : 0;
        const compare = {
            name: byName,
            "price-asc": (a, b) => a.priceValue - b.priceValue || byName(a, b),
            "price-desc": (a, b) => b.priceValue - a.priceValue || byName(a, b),
        }[state.sortOrder];

        return items.sort(
            compare || ((a, b) => ranks.get(a) - ranks.get(b) || byName(a, b)),
        );
    }

    function getCatalogPagination(state, totalItems) {
        const totalPages = Math.max(
            1,
            Math.ceil(totalItems / CATALOG_PAGE_SIZE),
        );
        const currentPage = Math.min(
            totalPages,
            Math.max(1, Number(state.catalogPage || 1)),
        );

        return {
            pageSize: CATALOG_PAGE_SIZE,
            totalItems,
            totalPages,
            currentPage,
            startIndex:
                totalItems === 0
                    ? 0
                    : (currentPage - 1) * CATALOG_PAGE_SIZE + 1,
            endIndex: Math.min(currentPage * CATALOG_PAGE_SIZE, totalItems),
        };
    }

    function summarizeCart(cartItems) {
        const itemCount = cartItems.reduce(
            (sum, item) => sum + Number(item.quantity || 0),
            0,
        );
        const subtotal = cartItems.reduce(
            (sum, item) =>
                sum + parsePrice(item.price) * Number(item.quantity || 0),
            0,
        );

        return {
            lineCount: cartItems.length,
            itemCount,
            subtotal,
            total: subtotal,
        };
    }

    function getPaymentSources(storeConfig) {
        const paymentSources = Array.isArray(storeConfig?.paymentSources)
            ? storeConfig.paymentSources
            : [];

        return paymentSources.map((source) => ({
            id: String(source?.id || "").trim(),
            label: String(source?.label || source?.id || "").trim(),
            balance: Number(source?.balance || 0),
            enabled: source?.enabled !== false,
            detail: String(source?.detail || "").trim(),
        }));
    }

    function getPaymentSourceById(storeConfig, paymentSourceId) {
        const sourceId = String(paymentSourceId || "").trim();
        return getPaymentSources(storeConfig).find(
            (source) => source.id === sourceId,
        );
    }

    StorefrontApp.getters = {
        formatTitle,
        formatCurrency,
        parsePrice,
        getSelectionKey,
        getStoreState,
        getStoreHeader,
        getStoreBreadcrumbs,
        hasActiveFilters,
        isShowingItems,
        getSelectedDepartment,
        getScopeKeys,
        getDepartmentLinks,
        getTypeOptions,
        getSelectionLabel,
        formatType,
        getCatalogProgress,
        getVisibleItems,
        getCatalogPagination,
        summarizeCart,
        getPaymentSources,
        getPaymentSourceById,
    };
})();
