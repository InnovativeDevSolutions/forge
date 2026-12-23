(function () {
    const StorefrontApp = (window.StorefrontApp = window.StorefrontApp || {});
    const { h } = StorefrontApp.runtime;
    const getters = StorefrontApp.getters;
    const actions = StorefrontApp.actions;
    const media = StorefrontApp.media;
    const scopeAttr = "data-ui-store-cards";

    StorefrontApp.componentFns = StorefrontApp.componentFns || {};

    function createGrid(className, children) {
        media.scheduleTextureObservation();

        return h(
            "div",
            {
                [scopeAttr]: "",
                className: "catalog-grid-shell",
            },
            h(
                "div",
                {
                    className: `catalog-grid ${className}`,
                    "data-preserve-scroll-id": "catalog-grid",
                },
                children,
            ),
        );
    }

    function formatDescription(description, fallbackValue) {
        const rawDescription = String(description || "").trim();
        if (!rawDescription) {
            return fallbackValue;
        }

        const htmlDescription = rawDescription
            .replace(/<\s*br\s*\/?\s*>/gi, "\n")
            .replace(/<\/\s*p\s*>/gi, "\n")
            .replace(/<\s*li\s*>/gi, "- ")
            .replace(/<\/\s*li\s*>/gi, "\n");
        const scratch = document.createElement("div");
        scratch.innerHTML = htmlDescription;

        const textDescription = String(
            scratch.textContent || scratch.innerText || "",
        )
            .replace(/\u00a0/g, " ")
            .replace(/[ \t]+\n/g, "\n")
            .replace(/\n{3,}/g, "\n\n")
            .trim();

        return textDescription || fallbackValue;
    }

    // A game picture, or a crate icon until it loads or when there is none.
    // Editor previews (.jpg) are photos with their own background, and the
    // frame matches it; inventory icons are cut-outs and keep a margin.
    StorefrontApp.componentFns.ItemImage = function ItemImage(image, name) {
        const source = media.getTextureSource(image);
        return h(
            "div",
            {
                className: /\.jpe?g$/i.test(image)
                    ? "item-image is-photo"
                    : "item-image",
                "data-store-texture-path": image || "",
            },
            source
                ? h("img", { key: "image", src: source, alt: name })
                : h(
                      "svg",
                      {
                          key: "placeholder",
                          className: "store-icon",
                          viewBox: "0 0 24 24",
                          "aria-hidden": "true",
                      },
                      h("path", { d: "M3 7.5L12 3l9 4.5v9L12 21l-9-4.5z" }),
                      h("path", { d: "M3 7.5l9 4.5l9-4.5M12 12v9" }),
                  ),
        );
    };

    StorefrontApp.componentFns.DepartmentTile = function DepartmentTile(card) {
        return h(
            "button",
            {
                key: "department:" + card.id,
                type: "button",
                className: "department-tile",
                onClick: () => actions.browseDepartment(card.id),
            },
            StorefrontApp.componentFns.ItemImage(card.image, ""),
            h("strong", { className: "tile-label" }, card.label),
            h("span", { className: "tile-copy" }, card.copy),
        );
    };

    StorefrontApp.componentFns.QuantityStepper = function QuantityStepper(
        code,
        quantity,
    ) {
        return h(
            "div",
            { className: "qty-stepper" },
            h(
                "button",
                {
                    type: "button",
                    title: "Remove one",
                    "aria-label": "Remove one",
                    onClick: () => actions.decrementCartItem(code),
                },
                "−",
            ),
            h("span", null, quantity),
            h(
                "button",
                {
                    type: "button",
                    title: "Add one",
                    "aria-label": "Add one",
                    onClick: () => actions.incrementCartItem(code),
                },
                "+",
            ),
        );
    };

    StorefrontApp.componentFns.ProductCard = function ProductCard(
        item,
        quantityInCart,
    ) {
        const description = formatDescription(item.description, "");
        const supplier = [item.sideLabel, item.factionName]
            .filter(Boolean)
            .join(" · ");

        return h(
            "article",
            { key: "item:" + item.code, className: "product-card" },
            StorefrontApp.componentFns.ItemImage(item.image, item.name),
            h(
                "div",
                { className: "product-info" },
                h(
                    "strong",
                    { className: "product-name", title: item.name },
                    item.name,
                ),
                h(
                    "span",
                    { className: "product-type" },
                    getters.formatType(item.type) || item.className,
                    supplier ? ` · ${supplier}` : "",
                ),
                // The server's stand-in text says nothing about the item.
                description && !/^live .* generated from/i.test(description)
                    ? h("p", { className: "product-copy" }, description)
                    : null,
            ),
            h(
                "div",
                { className: "product-buy" },
                h(
                    "span",
                    { className: "product-price" },
                    item.price || "Pending",
                ),
                quantityInCart > 0
                    ? h(
                          "div",
                          { key: "stepper" },
                          StorefrontApp.componentFns.QuantityStepper(
                              item.code,
                              quantityInCart,
                          ),
                      )
                    : h(
                          "button",
                          {
                              key: "add",
                              type: "button",
                              className: "store-btn store-btn-primary",
                              onClick: () => actions.addToCart(item),
                          },
                          "Add to cart",
                      ),
            ),
        );
    };

    StorefrontApp.componentFns.EmptyStateCard = function EmptyStateCard({
        isLoading,
        title,
        copy,
        actionLabel,
        onAction,
    }) {
        return h(
            "article",
            { key: "empty-state", className: "empty-state" },
            isLoading
                ? h("span", { key: "spinner", className: "store-spinner" })
                : null,
            h("strong", { key: "title" }, title),
            h("p", { key: "copy" }, copy),
            actionLabel && typeof onAction === "function"
                ? h(
                      "button",
                      {
                          key: "action",
                          type: "button",
                          className: "store-btn store-btn-secondary",
                          onClick: onAction,
                      },
                      actionLabel,
                  )
                : null,
        );
    };

    StorefrontApp.componentFns.TileGrid = function TileGrid(children) {
        return createGrid("is-tiles", children);
    };

    StorefrontApp.componentFns.ProductGrid = function ProductGrid(children) {
        return createGrid("is-products", children);
    };

    // The first and last page, and the ones around the current page. A 0
    // stands for a gap.
    function getPageNumbers(currentPage, totalPages) {
        const pages = [];
        for (let page = 1; page <= totalPages; page += 1) {
            if (
                page === 1 ||
                page === totalPages ||
                Math.abs(page - currentPage) <= 2
            ) {
                pages.push(page);
            } else if (pages[pages.length - 1] !== 0) {
                pages.push(0);
            }
        }
        return pages;
    }

    StorefrontApp.componentFns.CatalogPager = function CatalogPager({
        currentPage,
        totalPages,
    }) {
        if (totalPages <= 1) {
            return null;
        }

        return h(
            "nav",
            {
                [scopeAttr]: "",
                className: "catalog-pager",
                "aria-label": "Pages",
            },
            h(
                "button",
                {
                    type: "button",
                    className: "page-btn",
                    disabled: currentPage <= 1,
                    onClick: () => actions.goToPreviousCatalogPage(),
                },
                "‹ Previous",
            ),
            getPageNumbers(currentPage, totalPages).map((page) =>
                page === 0
                    ? h("span", { className: "page-gap" }, "…")
                    : h(
                          "button",
                          {
                              type: "button",
                              className:
                                  page === currentPage
                                      ? "page-btn is-active"
                                      : "page-btn",
                              onClick: () => actions.goToCatalogPage(page),
                          },
                          page,
                      ),
            ),
            h(
                "button",
                {
                    type: "button",
                    className: "page-btn",
                    disabled: currentPage >= totalPages,
                    onClick: () => actions.goToNextCatalogPage(totalPages),
                },
                "Next ›",
            ),
        );
    };
})();
