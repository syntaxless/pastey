<?php
// Settings: the upload address and its key. Setup steps are in the README.
declare(strict_types=1);
require __DIR__ . '/lib/bootstrap.php';

if (!is_logged_in()) {
    header('Location: ' . base_url() . '/');
    exit;
}
if ($_SERVER['REQUEST_METHOD'] === 'POST' && check_csrf($_POST['csrf'] ?? null)
    && ($_POST['action'] ?? '') === 'new_key') {
    upload_key(true);
    header('Location: ' . base_url() . '/settings.php?newkey=1', true, 303);
    exit;
}

$csrf = csrf_token();
page_head(e(config('site_name')) . ' · Settings');
?>
<section class="card settings">
    <p><a class="small muted" href="<?= e(base_url()) ?>/">← Library</a></p>
    <h1>Settings</h1>
    <h2>Upload address</h2>
    <p class="small muted">One address for everything that uploads to Pastey: the iPhone shortcuts and the Mac menu bar app.</p>
    <?php if (isset($_GET['newkey'])): ?>
        <p class="small ok-text">New key made. The old address stops working: paste this one into your iPhone shortcuts and the Mac app.</p>
    <?php endif; ?>
    <label class="small">Keep it private: it lets anyone upload. Setup steps are in the README.
        <span class="copyrow">
            <input id="share-url" type="text" readonly value="<?= e(share_url()) ?>" onfocus="this.select()">
            <button class="btn small" type="button" data-copy="<?= e(share_url()) ?>">Copy</button>
        </span>
    </label>
    <p class="small" id="ios-links" hidden>Add the shortcuts on your iPhone, then paste the address above when asked:
        <a href="https://www.icloud.com/shortcuts/72a75e6a08954bcca669758b80eb7b2c">Pastey (videos)</a> · <a href="https://www.icloud.com/shortcuts/eb846ac8f1754313a39774a1eb304b2e">Pastey Photos</a></p>
    <p class="small" id="other-links">On a Mac, use the <a href="https://github.com/syntaxless/pastey/blob/main/README.md#mac-menu-bar-app">Mac menu bar app</a> and paste the address above. The iPhone shortcut links show up when you open this page on an iPhone or iPad.</p>
    <script>
    (function () {
        var ios = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
        document.getElementById('ios-links').hidden = !ios;
        document.getElementById('other-links').hidden = ios;
    })();
    </script>
    <form method="post" onsubmit="return confirm('Replace the existing key? Your iPhone shortcuts and the Mac app stop working until you paste the new address into each of them.')">
        <input type="hidden" name="action" value="new_key">
        <input type="hidden" name="csrf" value="<?= e($csrf) ?>">
        <button class="btn ghost small" type="submit">Make a new key</button>
    </form>
</section>
<?php
page_foot('<script type="module" src="' . e(asset_url('copy.js')) . '"></script>');
