(function(){
  var checks = Array.prototype.slice.call(document.querySelectorAll('.step-check'));
  var barFill = document.getElementById('barFill');
  var barText = document.getElementById('barText');
  var pageKey = location.pathname.split('/').pop() || 'index.html';
  var KEY = 'demo-anti-artex-checks-v2:' + pageKey;

  function load(){ try{ return JSON.parse(localStorage.getItem(KEY) || '{}'); }catch(e){ return {}; } }
  function save(state){ try{ localStorage.setItem(KEY, JSON.stringify(state)); }catch(e){} }
  function refresh(){
    if(!barFill || !barText) return;
    var done = checks.filter(function(c){ return c.checked; }).length;
    var pct = checks.length ? Math.round(done / checks.length * 100) : 0;
    barFill.style.width = pct + '%';
    barText.textContent = done + ' / ' + checks.length;
  }
  var state = load();
  checks.forEach(function(c){
    var id = c.getAttribute('data-step');
    if(state[id]) c.checked = true;
    c.addEventListener('change', function(){
      state[id] = c.checked; save(state); refresh();
    });
  });
  refresh();

  // Copy buttons
  Array.prototype.slice.call(document.querySelectorAll('.copy-btn')).forEach(function(btn){
    btn.addEventListener('click', function(){
      var pre = btn.closest('.codeblock').querySelector('pre code');
      var text = pre ? pre.innerText : '';
      function ok(){
        btn.textContent = 'Tersalin!'; btn.classList.add('copied');
        setTimeout(function(){ btn.textContent = 'Copy'; btn.classList.remove('copied'); }, 1500);
      }
      if(navigator.clipboard && navigator.clipboard.writeText){
        navigator.clipboard.writeText(text).then(ok, function(){ fallback(text, ok); });
      } else { fallback(text, ok); }
    });
  });
  function fallback(text, ok){
    var ta = document.createElement('textarea');
    ta.value = text; ta.style.position='fixed'; ta.style.opacity='0';
    document.body.appendChild(ta); ta.select();
    try{ document.execCommand('copy'); ok(); }catch(e){}
    document.body.removeChild(ta);
  }

  // Read the Docs style sidebar: search + version label
  var sidebar = document.querySelector('.layout > aside');
  var nav = sidebar ? sidebar.querySelector('nav') : null;
  if(sidebar && nav){
    var sw = document.createElement('div');
    sw.className = 'sidebar-search';
    sw.innerHTML = '<input type="search" id="navSearch" placeholder="Search docs..." aria-label="Search docs">';
    sidebar.insertBefore(sw, nav);
    var search = sw.querySelector('input');
    search.addEventListener('input', function(){
      var q = search.value.trim().toLowerCase();
      Array.prototype.slice.call(nav.querySelectorAll('a')).forEach(function(a){
        if(!a.classList.contains('ignore-search')){
          a.style.display = (!q || a.textContent.toLowerCase().indexOf(q) !== -1) ? '' : 'none';
        }
      });
      Array.prototype.slice.call(nav.querySelectorAll('.nav-sep')).forEach(function(sep){
        var next = sep.nextElementSibling, any = false;
        while(next && !next.classList.contains('nav-sep')){
          if(next.tagName === 'A' && next.style.display !== 'none'){ any = true; break; }
          next = next.nextElementSibling;
        }
        sep.style.display = (q && !any) ? 'none' : '';
      });
    });
    var ver = document.createElement('div');
    ver.className = 'side-version';
    ver.innerHTML = '<span>Version</span><strong>main</strong>';
    sidebar.appendChild(ver);
  }

  // Breadcrumb + Edit on GitHub
  var hero = document.querySelector('header.hero');
  if(hero){
    var page = location.pathname.split('/').pop() || 'index.html';
    var crumb = document.createElement('div');
    crumb.className = 'breadcrumb';
    var title = document.title.split(' — ')[0];
    crumb.innerHTML = '<span><a href="index.html">Docs</a> / ' + title + '</span>' +
      '<a class="edit-link" href="https://github.com/luhtaf/demo-anti-artex/blob/main/docs/' + page + '" target="_blank" rel="noopener">Edit on GitHub ↗</a>';
    hero.parentNode.insertBefore(crumb, hero);
  }

  // Right side "On this page" TOC
  var mainEl = document.querySelector('main');
  var layout = document.querySelector('.layout');
  if(mainEl && layout){
    var secs = Array.prototype.slice.call(mainEl.querySelectorAll('section'));
    var items = [];
    secs.forEach(function(sec, i){
      if(!sec.id) sec.id = 'sec-' + (i + 1);
      var h = sec.querySelector('.sec-head h2') || sec.querySelector('h2');
      if(h) items.push({ id: sec.id, text: h.textContent.trim() });
    });
    // Scenario pages: inject a "Stage X of Y" badge into each section heading
    if(/^0[1-5]-/.test(pageKey)){
      var stageSecs = secs.filter(function(sec){ return !!sec.querySelector('.sec-head h2'); });
      stageSecs.forEach(function(sec, i){
        var head = sec.querySelector('.sec-head');
        var h = sec.querySelector('.sec-head h2');
        var pill = document.createElement('span');
        pill.className = 'stage-pill';
        pill.textContent = 'Stage ' + (i + 1) + ' of ' + stageSecs.length;
        head.insertBefore(pill, h);
      });
    }
    if(items.length){
      var toc = document.createElement('aside');
      toc.className = 'toc';
      toc.setAttribute('aria-label', 'Daftar isi halaman');
      toc.innerHTML = '<div class="toc-title">On this page</div>' +
        '<ul class="toc-list">' + items.map(function(it){
          return '<li><a href="#' + it.id + '">' + it.text + '</a></li>';
        }).join('') + '</ul>' +
        '<div class="toc-version"><span class="toc-version-label">Version</span><strong>main</strong><span>· latest</span></div>';
      layout.appendChild(toc);
      var links = Array.prototype.slice.call(toc.querySelectorAll('a'));
      if('IntersectionObserver' in window){
        var obs = new IntersectionObserver(function(entries){
          entries.forEach(function(entry){
            if(entry.isIntersecting){
              links.forEach(function(l){
                l.classList.toggle('active', l.getAttribute('href') === '#' + entry.target.id);
              });
            }
          });
        }, { rootMargin: '-15% 0px -75% 0px' });
        secs.forEach(function(sec){ if(sec.querySelector('.sec-head h2')) obs.observe(sec); });
      }
    }
  }
})();
