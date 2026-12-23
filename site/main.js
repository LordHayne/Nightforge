// The DE/EN switch, the copy button and the fade-in. The head script has already picked the first
// language and decided whether sections may fade in (not with reduced motion).
(function () {
  var root = document.documentElement;

  // Each section fades up once when it comes into view; nothing moves after that.
  if (root.classList.contains('reveals')) {
    var observer = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (!entry.isIntersecting) return;
        entry.target.classList.add('in');
        observer.unobserve(entry.target);
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.08 });
    document.querySelectorAll('.reveal').forEach(function (el) { observer.observe(el); });
  }
  // A page may name its own (data-title-de/-en, data-description-de/-en on <html>), else the landing page's.
  var titles = {
    de: root.getAttribute('data-title-de') || 'Nightforge – Deine Spiele auf dem Mac',
    en: root.getAttribute('data-title-en') || 'Nightforge – Your games on your Mac'
  };
  var descriptions = {
    de: root.getAttribute('data-description-de') || 'Kostenloser Spiele-Launcher für Macs mit Apple-Chip: Steam, Epic und GOG in einer Bibliothek, mit Konsolenmodus für den Controller.',
    en: root.getAttribute('data-description-en') || 'A free game launcher for Apple silicon Macs: Steam, Epic and GOG in one library, with a console mode for controllers.'
  };

  function apply(lang) {
    root.setAttribute('data-lang', lang);
    root.lang = lang;
    document.title = titles[lang];
    var meta = document.querySelector('meta[name="description"]');
    if (meta) meta.setAttribute('content', descriptions[lang]);
    document.querySelectorAll('[data-set-lang]').forEach(function (button) {
      button.setAttribute('aria-pressed', String(button.getAttribute('data-set-lang') === lang));
    });
  }

  apply(root.getAttribute('data-lang') === 'de' ? 'de' : 'en');

  document.querySelectorAll('[data-set-lang]').forEach(function (button) {
    button.addEventListener('click', function () {
      var lang = button.getAttribute('data-set-lang');
      apply(lang);
      try { localStorage.setItem('nf-lang', lang); } catch (e) {}
    });
  });

  // The download buttons fetch the newest DMG straight away, and the line under them names its version.
  // Without an answer from GitHub everything stays as written: the buttons open the release page.
  var dmgLinks = document.querySelectorAll('[data-dmg]');
  if (dmgLinks.length && window.fetch) {
    fetch('https://api.github.com/repos/LordHayne/Nightforge/releases/latest', { headers: { Accept: 'application/vnd.github+json' } })
      .then(function (response) { return response.ok ? response.json() : null; })
      .then(function (release) {
        var dmg = release && (release.assets || []).filter(function (asset) { return /\.dmg$/.test(asset.name); })[0];
        if (!dmg) return;
        dmgLinks.forEach(function (link) {
          link.href = dmg.browser_download_url;
          // At the top, the download starts and the page goes on to what comes next: opening it.
          if (link.getAttribute('data-dmg') === 'show-install') {
            link.addEventListener('click', function () {
              var install = document.getElementById('install');
              var still = window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
              if (install) install.scrollIntoView({ behavior: still ? 'auto' : 'smooth' });
            });
          }
        });
        var version = String(release.tag_name || '').replace(/^v/, '');
        var megabytes = (dmg.size / 1e6).toFixed(1);
        document.querySelectorAll('[data-release-version]').forEach(function (el) { if (version) el.textContent = version; });
        document.querySelectorAll('[data-release-size]').forEach(function (el) {
          var de = el.closest('[lang]') && el.closest('[lang]').getAttribute('lang') === 'de';
          el.textContent = de ? megabytes.replace('.', ',') : megabytes;
          // The size has no written fallback: its part of the line shows once it is known.
          var part = el.closest('[hidden]');
          if (part) part.hidden = false;
        });
      })
      .catch(function () {});
  }

  document.querySelectorAll('[data-copy]').forEach(function (button) {
    button.addEventListener('click', function () {
      var text = document.getElementById(button.getAttribute('data-copy')).textContent.trim();
      var done = function () {
        button.classList.add('done');
        setTimeout(function () { button.classList.remove('done'); }, 1800);
      };
      if (navigator.clipboard && window.isSecureContext) {
        navigator.clipboard.writeText(text).then(done, function () { fallback(text); done(); });
      } else {
        fallback(text);
        done();
      }
    });
  });

  // The games page: search, the two filters, and a sheet for one game. Without JavaScript the covers unfold in place.
  var finder = document.querySelector('[data-finder]');
  if (finder) {
    var games = Array.prototype.slice.call(document.querySelectorAll('.game'));
    var field = finder.querySelector('[data-find]');
    var chosen = { kind: '', store: '' };
    // "Pokémon" and "pokemon", "man's" and "mans" are the same word here.
    var plain = function (text) { return text.toLowerCase().normalize('NFD').replace(/[^a-z0-9 ]/g, ''); };
    var show = function () {
      var words = plain(field.value).split(' ').filter(Boolean), count = 0;
      games.forEach(function (game) {
        var name = plain(game.getAttribute('data-name'));
        var fits = words.every(function (word) { return name.indexOf(word) >= 0; }) &&
          ['kind', 'store'].every(function (what) { return !chosen[what] || game.getAttribute('data-' + what) === chosen[what]; });
        game.hidden = !fits;
        if (fits) count++;
      });
      finder.querySelector('[data-found]').textContent = count;
      document.querySelector('[data-none]').hidden = count > 0;
    };
    field.addEventListener('input', show);
    finder.querySelectorAll('[data-pick]').forEach(function (group) {
      var what = group.getAttribute('data-pick');
      group.addEventListener('click', function (event) {
        var button = event.target.closest('button');
        if (!button) return;
        // A second click on a store lets go of it; "All" stands for no filter.
        var value = button.getAttribute('data-value');
        chosen[what] = chosen[what] === value ? '' : value;
        group.querySelectorAll('button').forEach(function (other) {
          other.setAttribute('aria-pressed', String(other.getAttribute('data-value') === chosen[what]));
        });
        show();
      });
    });
    var hint = function () { field.placeholder = field.getAttribute('data-hint-' + root.getAttribute('data-lang')); };
    hint();
    document.querySelectorAll('[data-set-lang]').forEach(function (button) { button.addEventListener('click', hint); });

    var sheet = document.querySelector('[data-sheet]');
    if (sheet && sheet.showModal) {
      games.forEach(function (game) {
        game.querySelector('summary').addEventListener('click', function (event) {
          event.preventDefault();
          var body = sheet.querySelector('[data-sheet-body]');
          body.textContent = '';
          body.appendChild(game.querySelector('.cover').cloneNode(true));
          var text = game.querySelector('.sheet').cloneNode(true);
          text.querySelector('h2').insertAdjacentElement('afterend', game.querySelector('.state').cloneNode(true));
          body.appendChild(text);
          sheet.showModal();
        });
      });
      sheet.addEventListener('click', function (event) { if (event.target === sheet) sheet.close(); });
    }
    finder.hidden = false;
    show();
  }

  // Older browsers and plain http: copy through a hidden text field.
  function fallback(text) {
    var field = document.createElement('textarea');
    field.value = text;
    field.setAttribute('readonly', '');
    field.style.position = 'fixed';
    field.style.opacity = '0';
    document.body.appendChild(field);
    field.select();
    try { document.execCommand('copy'); } catch (e) {}
    document.body.removeChild(field);
  }
})();
