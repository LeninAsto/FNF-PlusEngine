import { expect, test } from '@playwright/test';

test.beforeEach(async ({ page }) => {
  await page.route(/^https:\/\/(?:fonts\.googleapis\.com|fonts\.gstatic\.com|www\.youtube-nocookie\.com)\//, (route) => route.abort());
});

test('portal home links to guides and keeps the visitor counter', async ({ page }) => {
  await page.goto('/');
  await expect(page.getByRole('heading', { name: 'Create with Plus Engine.' })).toBeVisible();
  await expect(page.getByRole('link', { name: /Start creating/ })).toHaveAttribute('href', '/guide/first-mod/');
  await expect(page.locator('.site-counter img')).toHaveAttribute('src', /psych-plus-page/);
  expect(await page.locator('.visual img').evaluate((image: HTMLImageElement) => image.naturalWidth)).toBeGreaterThan(0);
});

test('Spanish home is translated and keeps the visitor counter', async ({ page }) => {
  await page.goto('/es/');
  await expect(page.getByRole('heading', { name: 'Crea con Plus Engine.' })).toBeVisible();
  await expect(page.locator('.site-counter img')).toHaveAttribute('src', /psych-plus-page/);
});

test('Spanish guide labels the English fallback and preserves the route', async ({ page }) => {
  await page.goto('/es/guide/modchart/');
  await expect(page.locator('.notice').first()).toContainText('pendiente');
  await expect(page.getByRole('link', { name: 'English', exact: true })).toHaveAttribute('href', '/guide/modchart/');
});

test('unified search finds Psych and Plus functions', async ({ page }) => {
  await page.goto('/reference/');
  await page.locator('#reference-search').fill('makeLuaSprite');
  await expect(page.locator('#search-results a').first()).toContainText('makeLuaSprite');
  await page.locator('#reference-search').fill('playLuaVideoSprite');
  await expect(page.locator('#search-results a').first()).toContainText('playLuaVideoSprite');
});

test('global search finds guide content from the header in both languages', async ({ page }) => {
  await page.goto('/');
  await page.locator('#global-search').fill('difficultySource');
  await page.locator('.global-search').evaluate((form: HTMLFormElement) => form.requestSubmit());
  await expect(page).toHaveURL(/reference\/\?q=difficultySource/);
  await expect(page.locator('#search-results a[href="/guide/difficulties/"]')).toBeVisible();
  await page.goto('/es/guide/first-mod/');
  await page.locator('#global-search').fill('dialogos');
  await page.locator('.global-search').evaluate((form: HTMLFormElement) => form.requestSubmit());
  await expect(page.locator('#search-results a[href="/es/guide/dialogues/"]')).toBeVisible();
});

test('search remains usable if an index cannot load', async ({ page }) => {
  await page.route('**/data/engine-api-index.json', route => route.abort());
  await page.goto('/reference/?q=dialogues');
  await expect(page.locator('#search-status')).toContainText('incomplete index');
  await expect(page.locator('#search-results a[href="/guide/dialogues/"]')).toBeVisible();
});

test('sidebar categories collapse independently and open the current guide', async ({ page }) => {
  await page.goto('/guide/dialogues/');
  const groups = page.locator('.doc-sidebar .sidebar-section');
  const current = groups.filter({ has: page.locator('a[aria-current="page"]') });
  await expect(current).toHaveAttribute('open', '');
  const other = groups.filter({ hasText: 'Getting started' });
  await expect(other).not.toHaveAttribute('open', '');
  await other.locator('summary').click();
  await expect(other).toHaveAttribute('open', '');
  await expect(current).toHaveAttribute('open', '');
});

test('search reaches ActorFrame methods and additional engine callbacks', async ({ page }) => {
  await page.goto('/reference/');
  await page.locator('#reference-search').fill('SetInputPlayer');
  const actorMethod = page.locator('#search-results a').filter({ hasText: 'ActorFrame' }).first();
  await expect(actorMethod).toHaveAttribute('href', '/guide/actorframe/#SetInputPlayer');
  await actorMethod.click();
  await expect(page.locator('#SetInputPlayer')).toContainText('SetInputPlayer');
  await expect(page.locator('article')).toContainText('without implementing');
  await page.goto('/reference/');
  await page.locator('#reference-search').fill('extraNoteHitPre');
  await page.locator('#search-results a').filter({ hasText: 'Callback' }).first().click();
  await expect(page.locator('#extraNoteHitPre')).toContainText('lineId');
  await expect(page.locator('#extraNoteHitPre')).toContainText('Note object');
  await expect(page.getByRole('link', { name: 'View dispatch in source' }).first()).toHaveAttribute('href', /PlayState\.hx#L5651$/);
});

test('search exposes hxscript type imports with availability conditions', async ({ page }) => {
  await page.goto('/reference/');
  await page.locator('#reference-search').fill('away3d.entities.Mesh');
  await page.locator('#search-results a').filter({ hasText: 'hxscript' }).first().click();
  await expect(page.locator('[id="away3d.entities.Mesh"]')).toContainText('desktop || mobile');
  await expect(page.locator('article')).toContainText('may skip blocked classes');
  await expect(page.locator('article')).toContainText('not a guarantee for Iris');
});

test('gameplay HScript inventory distinguishes compile-time branches', async ({ page }) => {
  await page.goto('/reference/source/psychlua-backend-hscript/#__isWindows-463');
  await expect(page.locator('#__isWindows-463')).toContainText('HSCRIPT_ALLOWED && windows');
  await expect(page.locator('#__isWindows-465')).toContainText('!(windows)');
  await expect(page.locator('#FlxG-364')).toContainText('compatibility wrapper');
  await page.goto('/guide/hscript-gameplay/');
  await expect(page.locator('article')).toContainText('safe dimensions on mobile');
});

test('custom modifier guide explains Lua callback and activation semantics', async ({ page }) => {
  await page.goto('/guide/custom-modifiers/');
  await expect(page.locator('article')).toContainText('position, params, modifierName');
  await expect(page.locator('article')).toContainText('this Lua bridge does not copy');
  await expect(page.locator('article')).toContainText('string none');
  await page.getByRole('link', { name: 'Lua registrations' }).click();
  await expect(page.locator('#createModifier-619')).toContainText('createModifier');
});

test('modifier reference groups source values, uses Plus syntax and has compact cards', async ({ page }) => {
  await page.goto('/reference/plus/modifiers/#Drunk');
  const drunk = page.locator('#Drunk');
  await expect(drunk).toContainText('drunkSpeed');
  await expect(drunk).toContainText('does not read a drunkMult');
  await expect(drunk).toContainText("set('drunkSpeed', 0, 0.5)");
  await expect(page.locator('#Reverse')).toContainText('playfield installs Reverse by default');
  await expect(page.locator('article video')).toHaveCount(0);
  await expect(drunk.locator('h2').first()).toHaveCSS('margin-top', '0px');
  await page.goto('/reference/');
  await page.locator('#reference-search').fill('drunkSpeed');
  await expect(page.locator('#search-results a').filter({ hasText: 'Modifier value · Drunk' }).first()).toHaveAttribute('href', '/reference/plus/modifiers/#Drunk-drunkSpeed');
  await page.locator('#reference-search').fill('beatMult');
  await expect(page.locator('#search-results a').filter({ hasText: 'Generated modifier value · Beat' }).first()).toHaveAttribute('href', '/reference/plus/modifiers/#Beat-beatMult');
  await page.goto('/reference/plus/modchart/#addModifier');
  await expect(page.locator('#addModifier')).toContainText('field:Dynamic = "all", ?beat:Null<Float>');
  await expect(page.locator('#addModifier')).toContainText('editor importer');
});

test('ActorFrame API is searchable and links to reviewed definitions', async ({ page }) => {
  await page.goto('/reference/');
  await page.locator('#reference-search').fill('ActorFrame.loadXML');
  await page.locator('#search-results a').filter({ hasText: 'Lua prelude' }).first().click();
  await expect(page.locator('[id="ActorFrame.loadXML"]')).toContainText('XML bridge');
  await expect(page.locator('article')).toContainText('Mirin is a separate template');
});

test('module loader documentation is searchable and describes caching', async ({ page }) => {
  await page.goto('/reference/');
  await page.locator('#reference-search').fill('requireComponent');
  await page.locator('#search-results a').filter({ hasText: 'mod extension loader' }).first().click();
  await expect(page.locator('#requireComponent')).toBeVisible();
  await expect(page.locator('article')).toContainText('at most 96 ASCII');
  await expect(page.locator('article')).toContainText('including false');
  await expect(page.locator('article')).toContainText('supported legacy and V2 mod formats');
});

test('global HScript callbacks are searchable separately from gameplay', async ({ page }) => {
  await page.goto('/reference/');
  await page.locator('#reference-search').fill('onStartTransition');
  await page.locator('#search-results a').filter({ hasText: 'Global HScript callback' }).first().click();
  await expect(page.locator('#onStartTransition')).toContainText('switch or reset still occurs');
  await page.goto('/guide/hscript-and-global/');
  await expect(page.locator('article')).toContainText('GlobalScript.hx');
  await expect(page.locator('article')).toContainText('is skipped');
});

test('new portal uses independent assets and its own API pages', async ({ page }) => {
  await page.goto('/');
  await expect(page.locator('script[src*="portal.js"]')).toHaveCount(1);
  await expect(page.locator('script[src*="site.js"]')).toHaveCount(0);
  await expect(page.getByRole('link', { name: /Psych Lua API/ })).toHaveAttribute('href', '/reference/#psych-api');
  await page.goto('/reference/');
  await expect(page.locator('script[src*="psych.js"]')).toHaveCount(0);
});

test('guides and modern API reference are available directly', async ({ page }) => {
  await page.goto('/guide/build-windows/');
  await expect(page.getByRole('heading', { name: 'Build on Windows' })).toBeVisible();
  await expect(page.locator('article')).toContainText('windows-lib.bat');
  await page.goto('/reference/psych/spritesheet/#makeLuaSprite');
  await expect(page.locator('#makeLuaSprite')).toContainText('makeLuaSprite');
  await expect(page.locator('#makeLuaSprite')).toContainText('Source registrations');
  await page.goto('/reference/source/psychlua-modchartfunctions/#addModifier-179');
  await expect(page.locator('#addModifier-179')).toContainText('field:Dynamic = "all"');
  await expect(page.locator('#addModifier-179')).toContainText('Registers a named modifier');
  await page.goto('/reference/source/psychlua-modchartfunctions/#getCurrentBeat-1216');
  await expect(page.locator('#getCurrentBeat-1216')).toContainText('not BPM-map-aware');
  await page.goto('/reference/callbacks/#goodNoteHit');
  await expect(page.locator('#goodNoteHit')).toContainText('Note object');
  await page.goto('/reference/source/psychlua-shaderfunctions/#initLuaShader-30');
  await expect(page.locator('#initLuaShader-30')).toContainText('shader');
});

test('gameplay callbacks document TemplateScript arguments and examples', async ({ page }) => {
  await page.goto('/reference/callbacks/#onSpawnNote');
  const spawn = page.locator('#onSpawnNote');
  await expect(spawn).toContainText('Index of the note in the notes group');
  await expect(spawn).toContainText('getPropertyFromGroup');
  await expect(page.getByRole('link', { name: 'View in TemplateScript.lua' }).first()).toHaveAttribute('href', /\/main\/docs\/scripts\/TemplateScript\.lua#L/);
  await page.goto('/reference/callbacks/#onCountdownTick');
  await expect(page.locator('#onCountdownTick')).toContainText('0 = Three');
  await expect(page.locator('#onCountdownTick')).toContainText('HScript receives the tick enum');
  await page.goto('/reference/callbacks/#onStartCountdown');
  await expect(page.locator('#onStartCountdown')).toContainText('Function_Stop');
  await expect(page.locator('#onStartCountdown')).toContainText('startCountdown()');
});

test('known imported signature differences highlight the reviewed source', async ({ page }) => {
  await page.goto('/reference/psych/camera/#cameraFade');
  const fade = page.locator('#cameraFade');
  await expect(fade).toContainText('forced:Bool, ?fadeOut:Bool = false');
  await expect(fade).toContainText('last two arguments are booleans');
  await expect(fade.locator('details').first()).not.toHaveAttribute('open');
  await page.goto('/reference/psych/uncategorized/#getRandomBool');
  await expect(page.locator('#getRandomBool')).toContainText('chance:Float = 50');
  await expect(page.locator('#getRandomBool')).toContainText('archived 0.5 default');
  await page.goto('/reference/psych/flxanimate/#makeFlxAnimateSprite');
  await expect(page.locator('#makeFlxAnimateSprite')).toContainText('tag, x, y, loadFolder');
});

test('platform build guides include the reviewed native and ABI steps', async ({ page }) => {
  await page.goto('/guide/build-linux-macos/');
  await expect(page.locator('article')).toContainText('check-lime-linux-symbols.sh');
  await expect(page.locator('article')).toContainText('HXCPP_NO_CPP11');
  await expect(page.locator('article')).toContainText('modifies the Lime checkout');
  await page.goto('/guide/build-android/');
  await expect(page.locator('article')).toContainText('android_abi=arm64-v8a -ONLY_ARM64');
  await expect(page.locator('article')).toContainText('--abis arm64-v8a --verify-only');
  await expect(page.locator('article')).toContainText('matching package ID and signing certificate');
});

test('legacy reference paths redirect to the archive', async ({ page }) => {
  await page.goto('/pages/playstate/#startCountdown');
  await expect(page).toHaveURL(/\/old\/pages\/playstate\/#startCountdown$/);
  await expect(page.locator('#pageSearch')).toBeVisible();
});

test('legacy assets redirect and reduced motion disables portal animations', async ({ page, request }) => {
  const response = await request.get('/assets/psych.js', { maxRedirects: 0 });
  expect(response.status()).toBe(301);
  expect(response.headers().location).toBe('/old/assets/psych.js');
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.goto('/');
  await expect(page.locator('.hero-copy')).toHaveCSS('animation-name', 'none');
});

test('portal fits the mobile viewport', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto('/');
  await expect(page.getByRole('link', { name: /Start creating/ })).toBeVisible();
  await expect(page.getByRole('link', { name: 'Español', exact: true })).toBeInViewport();
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBeTruthy();
});

test('Psych search matches function names across all sections', async ({ page }) => {
  await page.goto('/pages/playstate/');
  await page.locator('#pageSearch').fill('makeLuaSprite');
  await expect(page.locator('#pageNav a')).toHaveCount(1);
  await expect(page.locator('#pageNav a').first()).toContainText('makeLuaSprite');
  await expect(page.locator('#pageNav a').first()).toHaveAttribute('href', /spritesheet.*makeLuaSprite/);
});

test('Plus search matches functions outside the current section', async ({ page }) => {
  await page.goto('/plus/pages/modifiers/');
  await page.locator('#pageSearch').fill('playLuaVideoSprite');
  await expect(page.locator('#pageNav a').first()).toContainText('playLuaVideoSprite');
  await expect(page.locator('#pageNav a').first()).toHaveAttribute('href', /video.*playLuaVideoSprite/);
});

test('community catalog filters, sorts and progressively loads videos', async ({ page }) => {
  await page.goto('/community/');
  await expect(page.getByRole('heading', { name: 'Creators and ports' })).toBeVisible();
  await expect(page.locator('body')).toHaveClass('portal');
  await expect(page.locator('.community-video-card')).toHaveCount(10);
  await expect(page.locator('#portsStatus')).toHaveText('10 of 150 videos');

  await page.locator('#loadMorePorts').click();
  await expect(page.locator('.community-video-card')).toHaveCount(20);

  await page.locator('#porterFilter').selectOption('junior07beta');
  await expect(page.getByRole('heading', { name: 'Junior07BETA' })).toBeVisible();
  await expect(page.locator('.community-video-card')).toHaveCount(10);
  await expect(page.locator('#communityHeroImage')).toHaveAttribute('src', /junior07beta\.jpg/);
  await expect(page.locator('.video-channel-link')).toHaveCount(0);
  await expect(page.locator('.compatibility-state')).toHaveCount(0);

  const mostPopular = await page.evaluate(async () => {
    const data = await fetch('../data/ports.json').then((response) => response.json());
    return data.videos.filter((video) => video.porter === 'junior07beta').sort((left, right) => right.views - left.views)[0].id;
  });
  await page.locator('#videoSort').selectOption('popular');
  await expect(page.locator('.video-poster').first()).toHaveAttribute('data-video-id', mostPopular);
  await page.locator('.video-poster').first().click();
  await expect(page.locator('.community-video-card iframe')).toHaveCount(1);
});

test('Spanish community and reference content use the portal layout', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto('/es/community/');
  await expect(page.getByRole('heading', { name: 'Creadores y ports' })).toBeVisible();
  await expect(page.locator('.community-video-card')).toHaveCount(10);
  expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(390);
  await page.goto('/reference/variables/#defaultPlayerStrumX0');
  await expect(page.locator('#defaultPlayerStrumX0')).toContainText('depends on the current layout');
  await expect(page.locator('#defaultPlayerStrumX0')).not.toContainText('732');
  await expect(page.locator('#PlusVersion')).toContainText('Plus Engine version');
  await page.goto('/reference/plus/modchart/#setPercent');
  await expect(page.locator('#setPercent')).not.toContainText('Parameter used by this callback');
  await expect(page.locator('#setPercent')).toContainText('Player index');
});

test('advanced guides describe native libraries and launchable scripted classes', async ({ page }) => {
  await page.goto('/guide/native-libraries/');
  await expect(page.locator('article')).toContainText('CFFI');
  await expect(page.locator('article')).toContainText('not an arbitrary DLL');
  await page.goto('/guide/launchable-mods/');
  await expect(page.locator('article')).toContainText('launchState');
  await page.goto('/guide/custom-classes/');
  await expect(page.locator('article')).toContainText('buildScripted');
});

test('Plus variables explain scope instead of presenting parameters as globals', async ({ page }) => {
  await page.goto('/reference/plus/variables/');
  await expect(page.getByRole('heading', { name: 'Variables and context' })).toBeVisible();
  await expect(page.locator('article')).toContainText('not standalone globals');
  await expect(page.locator('article')).toContainText('params.percent');
  await expect(page.locator('#x')).toHaveCount(0);
  await page.goto('/guide/script-lifecycle/');
  await expect(page.locator('article')).toContainText('before dispatching onCreatePost');
});

test('deprecations, NotITG shaders and GDI effects have practical guides', async ({ page }) => {
  await page.goto('/guide/deprecations/');
  await expect(page.locator('article')).toContainText('objectPlayAnimation');
  await expect(page.locator('article')).toContainText('onVideoFormatSetup');
  await page.goto('/guide/shaders/');
  await expect(page.locator('article')).toContainText('#pragma notitg');
  await expect(page.locator('article')).toContainText('openfl_TextureCoordv');
  await page.goto('/guide/gdi-effects/');
  await expect(page.locator('article')).toContainText('ScreenGlitches');
  await expect(page.locator('article')).toContainText('SetTitleTextToWindows');
  await page.goto('/guide/psych-lua-workflow/');
  await expect(page.locator('article')).toContainText('onTimerCompleted');
});

test('Plus home mirrors the Psych documentation shell', async ({ page }) => {
  await page.goto('/plus/');
  await expect(page.locator('.psych-layout')).toHaveCount(1);
  await expect(page.locator('.psych-sidebar')).toHaveCount(1);
  await expect(page.locator('.psych-hero')).toHaveCount(1);
  await expect(page.locator('#sectionSearch')).toBeVisible();
});

test('visitor counter is added at the end of every page', async ({ page }) => {
  await page.goto('/pages/playstate/');
  await expect(page.locator('body > .site-counter')).toHaveCount(1);
  await expect(page.locator('.site-counter-title')).toHaveText('Page Views');
  await expect(page.locator('.site-counter img')).toHaveAttribute('src', /count\.getloli\.com\/@psych-plus-page/);
});

test('mobile API navigation opens without horizontal overflow', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto('/pages/playstate/');
  await page.getByRole('button', { name: 'Menu' }).click();
  await expect(page.locator('body')).toHaveClass(/nav-open/);
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)).toBeTruthy();
});
