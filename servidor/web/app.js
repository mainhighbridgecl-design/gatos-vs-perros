/* Feral Wars — interacción del sitio. Vanilla JS, sin dependencias.
   Todo es opcional: si el JS falla, la página sigue siendo legible y navegable. */
(function () {
  "use strict";

  var menos = window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches;

  /* ---------- 1. Menú móvil ---------- */
  var ham = document.getElementById("hamburguesa");
  var menu = document.getElementById("menu");
  if (ham && menu) {
    ham.addEventListener("click", function () {
      var abierto = menu.classList.toggle("abierto");
      ham.setAttribute("aria-expanded", abierto ? "true" : "false");
      ham.setAttribute("aria-label", abierto ? "Cerrar menú" : "Abrir menú");
    });
    menu.addEventListener("click", function (e) {
      if (e.target.tagName === "A") {
        menu.classList.remove("abierto");
        ham.setAttribute("aria-expanded", "false");
      }
    });
    document.addEventListener("keydown", function (e) {
      if (e.key === "Escape" && menu.classList.contains("abierto")) {
        menu.classList.remove("abierto");
        ham.setAttribute("aria-expanded", "false");
        ham.focus();
      }
    });
  }

  /* ---------- 2. Barra al bajar + botón arriba ---------- */
  var barra = document.getElementById("barra");
  var arriba = document.getElementById("arriba");
  function alBajar() {
    var y = window.pageYOffset;
    if (barra) barra.classList.toggle("fija", y > 30);
    if (arriba) arriba.classList.toggle("visible", y > 500);
  }
  window.addEventListener("scroll", alBajar, { passive: true });
  alBajar();
  if (arriba) {
    arriba.addEventListener("click", function () {
      window.scrollTo({ top: 0, behavior: menos ? "auto" : "smooth" });
    });
  }

  /* ---------- 3. Aparecer al hacer scroll ---------- */
  var cajas = document.querySelectorAll("[data-revelar]");
  if ("IntersectionObserver" in window && !menos) {
    var obs = new IntersectionObserver(function (lista) {
      lista.forEach(function (e) {
        if (e.isIntersecting) { e.target.classList.add("visible"); obs.unobserve(e.target); }
      });
    }, { threshold: 0.12, rootMargin: "0px 0px -40px 0px" });
    Array.prototype.forEach.call(cajas, function (c) { obs.observe(c); });
  } else {
    Array.prototype.forEach.call(cajas, function (c) { c.classList.add("visible"); });
  }

  /* ---------- 4. Día / noche ---------- */
  var btnTema = document.getElementById("tema");
  var vsCiclo = document.getElementById("vsCiclo");
  try {
    var guardado = localStorage.getItem("fw-tema");
    if (guardado === "dia" || guardado === "noche") document.body.dataset.tema = guardado;
  } catch (e) {}
  function pintarCiclo() {
    if (vsCiclo) vsCiclo.textContent = document.body.dataset.tema === "dia" ? "día" : "noche";
  }
  pintarCiclo();
  if (btnTema) {
    btnTema.addEventListener("click", function () {
      var nuevo = document.body.dataset.tema === "dia" ? "noche" : "dia";
      document.body.dataset.tema = nuevo;
      pintarCiclo();
      try { localStorage.setItem("fw-tema", nuevo); } catch (e) {}
    });
  }

  /* ---------- 5. Filtro de razas ---------- */
  var filtros = document.querySelectorAll(".filtro");
  var razas = document.querySelectorAll(".raza");
  Array.prototype.forEach.call(filtros, function (b) {
    b.addEventListener("click", function () {
      Array.prototype.forEach.call(filtros, function (x) {
        x.classList.remove("activo");
        x.setAttribute("aria-pressed", "false");
      });
      b.classList.add("activo");
      b.setAttribute("aria-pressed", "true");
      var f = b.dataset.filtro;
      Array.prototype.forEach.call(razas, function (r) {
        r.classList.toggle("oculta", f !== "todas" && r.dataset.bando !== f);
      });
    });
  });

  /* ---------- 6. Visor de capturas ---------- */
  var visor = document.getElementById("visor");
  var visorImg = document.getElementById("visorImg");
  var visorPie = document.getElementById("visorPie");
  var botones = document.querySelectorAll(".galeria-btn");
  var indice = 0, ultimoFoco = null;

  function mostrar(i) {
    if (!botones.length) return;
    indice = (i + botones.length) % botones.length;
    var b = botones[indice];
    visorImg.src = b.dataset.img;
    visorImg.alt = b.querySelector("img").alt;
    visorPie.textContent = b.dataset.pie || "";
  }
  function abrir(i) {
    ultimoFoco = document.activeElement;
    mostrar(i);
    visor.hidden = false;
    document.body.style.overflow = "hidden";
    document.getElementById("visorCerrar").focus();
  }
  function cerrar() {
    visor.hidden = true;
    document.body.style.overflow = "";
    if (ultimoFoco) ultimoFoco.focus();
  }
  Array.prototype.forEach.call(botones, function (b, i) {
    b.addEventListener("click", function () { abrir(i); });
  });
  if (visor) {
    document.getElementById("visorCerrar").addEventListener("click", cerrar);
    document.getElementById("visorAnt").addEventListener("click", function () { mostrar(indice - 1); });
    document.getElementById("visorSig").addEventListener("click", function () { mostrar(indice + 1); });
    visor.addEventListener("click", function (e) { if (e.target === visor) cerrar(); });
    document.addEventListener("keydown", function (e) {
      if (visor.hidden) return;
      if (e.key === "Escape") cerrar();
      if (e.key === "ArrowLeft") mostrar(indice - 1);
      if (e.key === "ArrowRight") mostrar(indice + 1);
    });
  }

  /* ---------- 7. Bloques voxel del hero (canvas) ---------- */
  var lienzo = document.getElementById("heroVoxel");
  if (lienzo && !menos && lienzo.getContext) {
    var ctx = lienzo.getContext("2d");
    var ancho = 0, alto = 0, bloques = [], lazo = null, visible = true;
    var COLORES = ["#e8964a", "#528ce3", "#ffd35a", "#6b5636", "#8a6fb0"];

    function medir() {
      var dpr = Math.min(window.devicePixelRatio || 1, 2);
      ancho = lienzo.clientWidth;
      alto = lienzo.clientHeight;
      lienzo.width = Math.round(ancho * dpr);
      lienzo.height = Math.round(alto * dpr);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      crear();
    }
    function nuevo(inicial) {
      var lado = 16 + Math.random() * (ancho < 620 ? 30 : 52);
      return {
        x: Math.random() * ancho,
        y: inicial ? Math.random() * alto : alto + lado,
        lado: lado,
        color: COLORES[(Math.random() * COLORES.length) | 0],
        vel: 0.12 + Math.random() * 0.45,
        giro: (Math.random() - 0.5) * 0.5,
        vgiro: (Math.random() - 0.5) * 0.004,
        vaiven: Math.random() * Math.PI * 2,
        alfa: 0.18 + Math.random() * 0.3
      };
    }
    function crear() {
      var n = ancho < 620 ? 12 : (ancho < 1000 ? 20 : 30);
      bloques = [];
      for (var i = 0; i < n; i++) bloques.push(nuevo(true));
    }
    function cubo(b) {
      var s = b.lado;
      ctx.save();
      ctx.globalAlpha = b.alfa;
      ctx.translate(b.x, b.y);
      ctx.rotate(b.giro);
      ctx.fillStyle = b.color;
      ctx.fillRect(-s / 2, -s / 2, s, s);
      ctx.fillStyle = "rgba(255,255,255,.2)";
      ctx.fillRect(-s / 2, -s / 2, s, s * 0.2);
      ctx.fillStyle = "rgba(0,0,0,.28)";
      ctx.fillRect(s / 2 - s * 0.2, -s / 2, s * 0.2, s);
      ctx.strokeStyle = "rgba(0,0,0,.5)";
      ctx.lineWidth = Math.max(1, s * 0.045);
      ctx.strokeRect(-s / 2, -s / 2, s, s);
      ctx.beginPath();
      ctx.moveTo(-s / 2, 0); ctx.lineTo(s / 2, 0);
      ctx.moveTo(0, -s / 2); ctx.lineTo(0, s / 2);
      ctx.stroke();
      ctx.restore();
    }
    function pintar() {
      ctx.clearRect(0, 0, ancho, alto);
      for (var i = 0; i < bloques.length; i++) {
        var b = bloques[i];
        b.y -= b.vel;
        b.vaiven += 0.008;
        b.x += Math.sin(b.vaiven) * 0.25;
        b.giro += b.vgiro;
        if (b.y < -b.lado * 1.5) bloques[i] = nuevo(false);
        cubo(b);
      }
      lazo = requestAnimationFrame(pintar);
    }
    function arrancar() { if (!lazo) lazo = requestAnimationFrame(pintar); }
    function parar() { if (lazo) { cancelAnimationFrame(lazo); lazo = null; } }

    medir();
    arrancar();

    var tiempo = null;
    window.addEventListener("resize", function () {
      clearTimeout(tiempo);
      tiempo = setTimeout(medir, 180);
    });
    document.addEventListener("visibilitychange", function () {
      if (document.hidden) parar(); else if (visible) arrancar();
    });
    if ("IntersectionObserver" in window) {
      new IntersectionObserver(function (l) {
        visible = l[0].isIntersecting;
        if (visible && !document.hidden) arrancar(); else parar();
      }, { threshold: 0 }).observe(lienzo);
    }
  }

  /* ---------- 8. Fallback: si falta una imagen, dibujar un emblema ---------- */
  var GATO = "M9 8l6 5h18l6-5v19a13 13 0 0 1-13 13h-4A13 13 0 0 1 9 27z";
  var PERRO = "M9 5l6 4h18l6-4v21a14 14 0 0 1-14 14h-2A14 14 0 0 1 9 26zM9 19l-4 8h5zM39 19l4 8h-5z";

  function emblema(img) {
    if (!img || img.dataset.fallback === "1") return;
    img.dataset.fallback = "1";

    var caja = document.createElement("span");
    var bando = "";
    var padre = img.closest(".raza");
    if (padre) bando = padre.classList.contains("perros") ? "perros" : "gatos";

    caja.className = "emblema " + (bando || "marca") + " " + (img.className || "");
    caja.setAttribute("role", "img");
    caja.setAttribute("aria-label", img.alt || "Feral Wars");

    var d = bando === "perros" ? PERRO : GATO;
    var tam = padre ? 58 : 34;
    var svg =
      '<svg viewBox="0 0 48 48" width="' + tam + '" height="' + tam + '" aria-hidden="true" focusable="false">' +
      '<path d="' + d + '" fill="rgba(255,255,255,.9)"/>' +
      '<circle cx="19" cy="24" r="2.4" fill="#17121b"/><circle cx="29" cy="24" r="2.4" fill="#17121b"/>' +
      "</svg>";
    caja.innerHTML = svg + (padre ? "<b>" + (img.alt || "") + "</b>" : "");

    if (img.parentNode) img.parentNode.replaceChild(caja, img);
  }

  Array.prototype.forEach.call(
    document.querySelectorAll('img[src^="/img/razas/"], .hero-icono, .marca-img'),
    function (img) {
      img.addEventListener("error", function () { emblema(img); });
      if (img.complete && img.naturalWidth === 0) emblema(img);
    }
  );

  /* ---------- 9. Resaltar enlace activo en páginas internas ---------- */
  var rutaActual = window.location.pathname.replace(/\/$/, "") || "/";
  Array.prototype.forEach.call(document.querySelectorAll('.menu a, .pie a'), function (a) {
    var href = a.getAttribute("href");
    if (!href || href.indexOf("#") === 0 || href.indexOf("mailto:") === 0) return;
    var limpio = href.replace(/\/$/, "");
    if (limpio === rutaActual) a.setAttribute("aria-current", "page");
  });

})();
