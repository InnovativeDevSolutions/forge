---
seo:
  title: Persistent worlds for Arma 3
  description: Forge adds contracts, organizations, banking, a store, garages, a phone and a tablet to your Arma 3 server, and saves everything your players earn.
  ogImage: https://innovativedevsolutions.github.io/forge/images/landing/hero.webp
---

::u-page-hero
---
orientation: horizontal
---
#title
Persistent worlds for [Arma 3]{.text-primary}

#description
Forge gives your server contracts, organizations, banking, a store, garages, a
phone and a tablet. It saves what players earn, so they pick up where they left
off.

#links
  :::u-button
  ---
  color: primary
  size: xl
  icon: i-lucide-download
  to: https://github.com/InnovativeDevSolutions/forge/releases/latest
  target: _blank
  ---
  Download
  :::

  :::u-button
  ---
  color: neutral
  size: xl
  to: /getting-started
  trailing-icon: i-lucide-arrow-right
  variant: subtle
  ---
  Get started
  :::

  :::u-button
  ---
  color: neutral
  icon: i-simple-icons-github
  size: xl
  to: https://github.com/InnovativeDevSolutions/forge
  target: _blank
  variant: ghost
  ---
  GitHub
  :::

#default
![The Forge interaction menu open at a headquarters in Arma 3](images/landing/hero.webp){width="1600" height="900" :zoom="false"}
::

::u-page-section
#title
What your players get

#description
Everything opens inside the game, from the interaction menu, the tablet or a
place on the map.

#default
  ::::u-page-grid
  ---
  class: lg:grid-cols-3
  ---
    :::::u-page-card
    ---
    to: /getting-started/player-guide#cad-and-tasks
    spotlight: true
    ---
    #header
    ![Dispatch on the tablet, with a map of contracts](images/landing/dispatch.webp){width="960" height="600" :zoom="false" loading="lazy"}

    #title
    Contracts and dispatch

    #description
    Take contracts from a live map, assign them to groups and request support.
    :::::

    :::::u-page-card
    ---
    to: /getting-started/player-guide#organizations
    spotlight: true
    ---
    #header
    ![Organization overview with funds, members and faction standing](images/landing/organization.webp){width="960" height="600" :zoom="false" loading="lazy"}

    #title
    Organizations

    #description
    Start a company with shared funds and vehicles, and build its standing with each faction.
    :::::

    :::::u-page-card
    ---
    to: /getting-started/player-guide#store
    spotlight: true
    ---
    #header
    ![Store departments with uniforms, weapons and vehicles](images/landing/store.webp){width="960" height="600" :zoom="false" loading="lazy"}

    #title
    Store

    #description
    Buy gear, weapons and vehicles, and pay from your own money or your organization.
    :::::

    :::::u-page-card
    ---
    to: /getting-started/player-guide#bank-and-atm
    spotlight: true
    ---
    #header
    ![ATM menu at a village cash machine](images/landing/bank.webp){width="960" height="600" :zoom="false" loading="lazy"}

    #title
    Bank and ATMs

    #description
    Deposit, withdraw and transfer money, and get paid for the work you do.
    :::::

    :::::u-page-card
    ---
    to: /getting-started/player-guide#phone
    spotlight: true
    ---
    #header
    ![Phone home screen with its apps](images/landing/phone.webp){width="960" height="600" :zoom="false" loading="lazy"}

    #title
    Phone

    #description
    Call, text and email other players, and keep contacts and notes.
    :::::

    :::::u-page-card
    ---
    to: /getting-started/player-guide#garage-and-virtual-garage
    spotlight: true
    ---
    #header
    ![A pickup truck after being moved by the transport service](images/landing/vehicles.webp){width="960" height="600" :zoom="false" loading="lazy"}

    #title
    Vehicles and transport

    #description
    Store vehicles with their fuel and damage, and pay for a ride across the map.
    :::::

  ::::
::

::u-page-section
#title
Where do you want to start?

#default
  ::::u-page-grid
  ---
  class: lg:grid-cols-4
  ---
    :::::u-page-card
    ---
    icon: i-lucide-gamepad-2
    title: I want to play
    to: /getting-started/player-guide
    ---
    #description
    Load `@forge_mod` and `@forge_client`, then learn the menu, phone and tablet.
    :::::

    :::::u-page-card
    ---
    icon: i-lucide-server
    title: I run a server
    to: /getting-started/forge-webapi-setup
    ---
    #description
    Set up `@forge_server`, the Forge API and the database that saves progress.
    :::::

    :::::u-page-card
    ---
    icon: i-lucide-map
    title: I make missions
    to: /getting-started/mission-designer
    ---
    #description
    Place banks, stores, garages and tasks in Eden, without writing much code.
    :::::

    :::::u-page-card
    ---
    icon: i-lucide-code-xml
    title: I write code
    to: /getting-started/architecture
    ---
    #description
    See how the addons, the Rust extension and the API fit together.
    :::::
  ::::
::

::u-page-section
#title
For developers

#description
Forge combines SQF addons, a Rust extension, a web API and browser-based
screens. These guides cover each part.

#features
  :::u-page-feature
  ---
  icon: i-lucide-server-cog
  to: /server-extension
  ---
  #title
  Server extension

  #description
  The commands SQF can call, with examples. Saving happens in the background, off the game thread.
  :::

  :::u-page-feature
  ---
  icon: i-lucide-layers-3
  to: /server-modules
  ---
  #title
  Server modules

  #description
  How the bank, garage, organization, store, task and other modules work and store their data.
  :::

  :::u-page-feature
  ---
  icon: i-lucide-monitor-smartphone
  to: /client-addons
  ---
  #title
  Client addons

  #description
  The browser screens inside Arma, and the events that connect them to the game.
  :::

  :::u-page-feature
  ---
  icon: i-lucide-network
  to: /server-extension/icom
  ---
  #title
  ICOM events

  #description
  Send events between several servers through the Forge ICOM hub.
  :::

  :::u-page-feature
  ---
  icon: i-lucide-boxes
  to: /getting-started/module-reference
  ---
  #title
  Module reference

  #description
  Every addon and crate, and what each one is responsible for.
  :::

  :::u-page-feature
  ---
  icon: i-lucide-wrench
  to: /getting-started/development
  ---
  #title
  Development guide

  #description
  Set up the project, run the checks and find where new code belongs.
  :::

::
