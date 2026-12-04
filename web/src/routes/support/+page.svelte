<svelte:head>
  <title>Support — Seedkeep</title>
  <meta
    name="description"
    content="Get help with Seedkeep: iCloud sync, packet scanning, home location, and deleting your data."
  />
</svelte:head>

<a class="back-link" href="/">← Back to home</a>

<article class="support">
  <h1>Support</h1>

  <p>
    Email <a href="mailto:support@finklea.dev?subject=Seedkeep%20support"
      >support@finklea.dev</a
    >
    with the question, bug, or feature request. Please include:
  </p>
  <ul>
    <li>
      Your device model and OS version (on iPhone or iPad: Settings → General →
      About)
    </li>
    <li>The Seedkeep version and build, shown in the About section at the bottom of Settings</li>
    <li>What you were doing when it happened</li>
    <li>A screenshot or screen recording if visual</li>
  </ul>

  <h2>Common questions</h2>

  <h3>Packet scanning didn't recognize anything on my packet.</h3>
  <p>
    Scanning works best with flat, well-lit photos of the entire front and back
    of the packet. Avoid glare, shadows, and fingers over the text. Before
    saving, you can review the extracted growing information and edit the seed's
    name, variety, company, and notes, or choose + in the Seeds toolbar
    to enter a packet by hand. The Free option uses Apple's on-device foundation
    model when your device has it; without it, some fields may stay empty.
    Packet scanning is on iPhone and iPad. On Mac, add a seed with + (New seed)
    in the Seeds toolbar, or import a CSV from the toolbar's More actions menu or
    the Seeds menu in the menu bar.
  </p>

  <h3>How do I bring in my seed spreadsheet?</h3>
  <p>
    In Excel, Google Sheets or Numbers, save or download the sheet as CSV (in
    Excel, choose “CSV UTF-8”). In Seedkeep, open Seeds and choose Import CSV…
    from the menu at the top left on iPhone, or from More actions in the toolbar
    on iPad and Mac. The first row must hold the column names, with no title row
    above it. Seedkeep
    reads columns named for the seed's name or variety, crop or type, company or
    source, year, quantity or packets, status, location, tags and notes. Before
    anything is saved, a preview shows how many seeds will be added or updated and
    lists any columns Seedkeep did not import. Those columns stay in your file.
  </p>

  <h3>BYOK says that no API key is configured.</h3>
  <p>
    Open Settings → API keys and save a key for Anthropic or OpenAI, then choose
    BYOK under Settings → AI provider. If both keys are saved, Seedkeep uses
    Anthropic; clear the Anthropic key to use OpenAI. The key stays in the device
    Keychain and is sent only to that provider.
  </p>

  <h3>Changes are not appearing on another device.</h3>
  <p>
    Garden data syncs through your iCloud account, so each device must be signed
    in to iCloud. On each device, open Settings and choose “Sync now.” Also
    choose “Check iCloud account” to confirm that iCloud is available on that
    device.
  </p>

  <h3>Can I share my garden?</h3>
  <p>
    Not in this version. If someone has already shared their garden with you
    through iCloud, accept Apple's invitation while signed in to iCloud with your
    own Apple ID. You can view the shared garden, and edit it if the owner allows.
    Leave it at any time with Settings → Leave shared garden. Shared data stays in
    iCloud under the owner's account.
  </p>

  <h3>Why does Seedkeep ask for a home ZIP?</h3>
  <p>
    You can enter a 5-digit US ZIP code under Settings → Home location. Seedkeep
    looks it up in a table bundled in the app to find your USDA hardiness zone,
    approximate coordinates, and estimated frost dates. The lookup makes no
    network request, and the ZIP is stored only on that device. Planting windows
    use the zone and frost dates. The coordinates of your home location, derived
    from the ZIP, are sent to Apple WeatherKit to fetch a local forecast. Seedkeep
    does not request your device's location.
  </p>

  <h3>How do I delete my data?</h3>
  <p>
    The current app has no Seedkeep account and keeps no garden on a server.
    Deleting a seed, bed, or journal entry in the app hides it on all your synced
    devices; the record stays in your iCloud garden, marked as deleted, and so do
    its photos, so delete a photo itself first if you want it gone from iCloud.
    Deleting
    Seedkeep from an iPhone or iPad removes the copy on that device but not your
    iCloud garden. On Mac, deleting the app leaves its local data behind, so quit
    Seedkeep and also delete the folder ~/Library/Containers/app.seedkeep.ios. BYOK
    keys can remain in the Keychain, so clear them first under Settings → API keys.
    To delete the Seedkeep data in your iCloud account, first delete the Seedkeep
    app from all your devices, including this one, and remove the Mac folder. Then,
    on
    iPhone or iPad, open the Settings app, tap [your name], tap iCloud, open your
    iCloud storage, choose Seedkeep, and tap Delete Data. On Mac, open System
    Settings, click [your name], click iCloud, open your iCloud storage, and
    choose Seedkeep. See the <a href="/privacy">Privacy Policy</a> for details.
    Accounts from earlier test versions were deleted on November 19, 2026; a
    backup is kept until November 19, 2027. To have that data deleted sooner,
    email
    <a href="mailto:support@finklea.dev">support@finklea.dev</a>.
  </p>
</article>

<style>
  .back-link {
    display: inline-block;
    margin-bottom: var(--space-lg);
    font-size: 0.9rem;
    border-bottom: none;
  }

  .support h2 {
    margin-top: var(--space-xl);
  }

  .support ul {
    padding-left: 1.2rem;
  }

  .support li {
    margin-bottom: var(--space-sm);
  }
</style>
