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
})();
