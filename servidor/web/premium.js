/* ==========================================================
   FERAL WARS · CAPA VISUAL PREMIUM
   Se carga DESPUES de app.js. Solo agrega efectos.
   Si este archivo falla, la pagina sigue funcionando igual.
   ========================================================== */
(function () {
  "use strict";

  var doc = document;
  var raiz = doc.documentElement;
  var reducir = window.matchMedia("(prefers-reduced-motion: reduce)");
  var punteroFino = window.matchMedia("(hover: hover) and (pointer: fine)");

  /* ========================================================
     0. PERFIL DE RENDIMIENTO
     Celulares antiguos, ahorro de datos o movimiento reducido
     entran en modo liviano: se apagan canvas, parallax y halo.
     ======================================================== */
  function esLiviano() {
    if (reducir.matches) return true;

    var memoria = navigator.deviceMemory || 8;
    var nucleos = navigator.hardwareConcurrency || 8;
    var conexion = navigator.connection || null;

    if (memoria <= 4) return true;
    if (nucleos <= 4) return true;
    if (conexion && conexion.saveData) return true;
    if (conexion && /(^|-)2g$/.test(conexion.effectiveType || "")) return true;
    if (window.innerWidth < 560 && memoria <= 6) return true;

    return false;
  }

  var liviano = esLiviano();

  if (liviano) {
    raiz.classList.add("fw-liviano");
  }

  function animar(fn) {
    window.requestAnimationFrame(fn);
  }

  /* ========================================================
     1. BARRA DE PROGRESO DE LECTURA
     ======================================================== */
  var progreso = doc.createElement("div");
  progreso.className = "fw-progreso";
  progreso.setAttribute("aria-hidden", "true");
  doc.body.appendChild(progreso);

  var pidiendoProgreso = false;

  function actualizarProgreso() {
    var alto = doc.documentElement.scrollHeight - window.innerHeight;
    var valor = alto > 0 ? window.scrollY / alto : 0;

    progreso.style.setProperty("--avance", Math.min(1, Math.max(0, valor)).toFixed(4));
    pidiendoProgreso = false;
  }

  window.addEventListener(
    "scroll",
    function () {
      if (pidiendoProgreso) return;
      pidiendoProgreso = true;
      animar(actualizarProgreso);
    },
    { passive: true }
  );

  window.addEventListener("resize", actualizarProgreso, { passive: true });
  actualizarProgreso();

  /* ========================================================
     2. ENTRADA ESCALONADA DE LOS HIJOS DE CADA SECCION
     app.js ya pone la clase "visible"; aca solo numeramos.
     ======================================================== */
  var gruposEscalonados = [
    ".bandos > *",
    ".razas-grid > .raza",
    ".filtros > .filtro",
    ".modos > li",
    ".vivo > li",
    ".pasos > .paso",
    ".galeria > .foto",
    ".dev-grid > .dev-card",
    ".estado-lista > article"
  ];

  gruposEscalonados.forEach(function (selector) {
    var elementos = doc.querySelectorAll(selector);

    Array.prototype.forEach.call(elementos, function (elemento, indice) {
      elemento.classList.add("fw-hijo");
      elemento.style.setProperty("--i", String(indice % 14));
    });
  });

  /* ========================================================
     3. PARALLAX DEL HERO
     Escribe --px, --py y --sy. El CSS hace el resto.
     ======================================================== */
  var hero = doc.querySelector(".hero");

  if (hero && !liviano) {
    var objetivoX = 0;
    var objetivoY = 0;
    var actualX = 0;
    var actualY = 0;
    var corriendo = false;

    function bucleParallax() {
      actualX += (objetivoX - actualX) * 0.08;
      actualY += (objetivoY - actualY) * 0.08;

      hero.style.setProperty("--px", actualX.toFixed(4));
      hero.style.setProperty("--py", actualY.toFixed(4));

      if (Math.abs(objetivoX - actualX) > 0.001 || Math.abs(objetivoY - actualY) > 0.001) {
        animar(bucleParallax);
      } else {
        corriendo = false;
      }
    }

    function pedirBucle() {
      if (corriendo) return;
      corriendo = true;
      animar(bucleParallax);
    }

    if (punteroFino.matches) {
      hero.addEventListener(
        "pointermove",
        function (evento) {
          var caja = hero.getBoundingClientRect();

          objetivoX = (evento.clientX - caja.left) / caja.width - 0.5;
          objetivoY = (evento.clientY - caja.top) / caja.height - 0.5;
          pedirBucle();
        },
        { passive: true }
      );

      hero.addEventListener("pointerleave", function () {
        objetivoX = 0;
        objetivoY = 0;
        pedirBucle();
      });
    }

    var pidiendoScrollHero = false;

    window.addEventListener(
      "scroll",
      function () {
        if (pidiendoScrollHero) return;
        pidiendoScrollHero = true;

        animar(function () {
          var avance = Math.min(1, window.scrollY / Math.max(1, window.innerHeight));
          hero.style.setProperty("--sy", avance.toFixed(4));
          pidiendoScrollHero = false;
        });
      },
      { passive: true }
    );
  }

  /* ========================================================
     4. BLOQUES FLOTANTES EXTRA CON PROFUNDIDAD
     ======================================================== */
  var contenedorBloques = doc.querySelector(".bloques");

  if (contenedorBloques && !liviano) {
    var cuantos = window.innerWidth < 700 ? 4 : 9;
    var tintes = ["var(--oro)", "var(--gatos)", "var(--perros)", "#9c6ad1"];
    var fragmento = doc.createDocumentFragment();

    for (var b = 0; b < cuantos; b += 1) {
      var cubo = doc.createElement("i");
      var profundidad = Math.random();

      cubo.className = "bloque fw-extra";
      cubo.style.left = (4 + Math.random() * 92).toFixed(2) + "%";
      cubo.style.top = (8 + Math.random() * 74).toFixed(2) + "%";
      cubo.style.backgroundColor = tintes[b % tintes.length];
      cubo.style.scale = (0.3 + profundidad * 0.85).toFixed(2);
      cubo.style.setProperty("--dur", (3.5 + Math.random() * 5).toFixed(2) + "s");
      cubo.style.setProperty("--op", (0.25 + profundidad * 0.6).toFixed(2));
      cubo.style.setProperty("--desenfoque", ((1 - profundidad) * 2.2).toFixed(2) + "px");
      cubo.style.animationDelay = (-Math.random() * 6).toFixed(2) + "s";

      fragmento.appendChild(cubo);
    }

    contenedorBloques.appendChild(fragmento);
  }

  /* ========================================================
     5. CHISPAS AMBIENTALES EN CANVAS
     Las mismas chispas doradas del juego, en el hero.
     ======================================================== */
  var canvas = null;
  var idChispas = 0;

  function iniciarChispas() {
    if (!hero || liviano || canvas) return;

    canvas = doc.createElement("canvas");
    canvas.className = "fw-chispas";
    canvas.setAttribute("aria-hidden", "true");
    hero.appendChild(canvas);

    var ctx = canvas.getContext("2d");
    var dpr = Math.min(window.devicePixelRatio || 1, 2);
    var ancho = 0;
    var alto = 0;
    var particulas = [];
    var total = window.innerWidth < 700 ? 26 : 54;

    function medir() {
      var caja = hero.getBoundingClientRect();

      ancho = Math.max(1, Math.floor(caja.width));
      alto = Math.max(1, Math.floor(caja.height));
      canvas.width = Math.floor(ancho * dpr);
      canvas.height = Math.floor(alto * dpr);
      canvas.style.width = ancho + "px";
      canvas.style.height = alto + "px";
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    }

    function nacer(particula) {
      particula.x = Math.random() * ancho;
      particula.y = alto + Math.random() * 60;
      particula.r = 0.7 + Math.random() * 1.9;
      particula.vy = -(0.14 + Math.random() * 0.44);
      particula.vx = (Math.random() - 0.5) * 0.22;
      particula.vida = 0;
      particula.total = 320 + Math.random() * 460;
      particula.tono = Math.random();
      return particula;
    }

    for (var p = 0; p < total; p += 1) {
      var nueva = nacer({});
      nueva.y = Math.random() * alto;
      nueva.vida = Math.random() * nueva.total;
      particulas.push(nueva);
    }

    function pintar() {
      ctx.clearRect(0, 0, ancho, alto);

      for (var i = 0; i < particulas.length; i += 1) {
        var punto = particulas[i];

        punto.x += punto.vx;
        punto.y += punto.vy;
        punto.vida += 1;

        if (punto.vida > punto.total || punto.y < -30) {
          nacer(punto);
          continue;
        }

        var fase = punto.vida / punto.total;
        var alfa = Math.sin(fase * Math.PI) * 0.75;

        if (alfa <= 0.01) continue;

        var color =
          punto.tono < 0.62
            ? "255, 211, 90"
            : punto.tono < 0.84
            ? "232, 150, 74"
            : "82, 140, 227";

        ctx.beginPath();
        ctx.arc(punto.x, punto.y, punto.r, 0, Math.PI * 2);
        ctx.fillStyle = "rgba(" + color + ", " + alfa.toFixed(3) + ")";
        ctx.shadowBlur = 9;
        ctx.shadowColor = "rgba(" + color + ", " + (alfa * 0.8).toFixed(3) + ")";
        ctx.fill();
      }

      idChispas = window.requestAnimationFrame(pintar);
    }

    medir();
    pintar();

    var pidiendoMedida = false;

    window.addEventListener(
      "resize",
      function () {
        if (pidiendoMedida) return;
        pidiendoMedida = true;

        animar(function () {
          medir();
          pidiendoMedida = false;
        });
      },
      { passive: true }
    );

    /* Se apaga cuando el hero sale de pantalla: ahorra bateria. */
    if ("IntersectionObserver" in window) {
      new IntersectionObserver(function (entradas) {
        entradas.forEach(function (entrada) {
          if (entrada.isIntersecting && !idChispas) {
            pintar();
          } else if (!entrada.isIntersecting && idChispas) {
            window.cancelAnimationFrame(idChispas);
            idChispas = 0;
          }
        });
      }).observe(hero);
    }
  }

  iniciarChispas();

  /* ========================================================
     6. REFLEJO QUE SIGUE AL CURSOR
     ======================================================== */
  if (punteroFino.matches && !reducir.matches) {
    var conReflejo = doc.querySelectorAll(".raza, .bando, .foto");

    Array.prototype.forEach.call(conReflejo, function (tarjeta) {
      tarjeta.addEventListener(
        "pointermove",
        function (evento) {
          var caja = tarjeta.getBoundingClientRect();

          tarjeta.style.setProperty(
            "--mx",
            (((evento.clientX - caja.left) / caja.width) * 100).toFixed(1) + "%"
          );
          tarjeta.style.setProperty(
            "--my",
            (((evento.clientY - caja.top) / caja.height) * 100).toFixed(1) + "%"
          );
        },
        { passive: true }
      );
    });
  }

  /* ========================================================
     7. BOTONES MAGNETICOS
     ======================================================== */
  if (punteroFino.matches && !reducir.matches) {
    var botones = doc.querySelectorAll(".btn, .filtro, .tema, .arriba");

    Array.prototype.forEach.call(botones, function (boton) {
      boton.addEventListener(
        "pointermove",
        function (evento) {
          var caja = boton.getBoundingClientRect();
          var dx = (evento.clientX - (caja.left + caja.width / 2)) / caja.width;
          var dy = (evento.clientY - (caja.top + caja.height / 2)) / caja.height;

          boton.style.setProperty("--iman-x", (dx * 7).toFixed(2) + "px");
          boton.style.setProperty("--iman-y", (dy * 6).toFixed(2) + "px");
        },
        { passive: true }
      );

      boton.addEventListener("pointerleave", function () {
        boton.style.setProperty("--iman-x", "0px");
        boton.style.setProperty("--iman-y", "0px");
      });
    });
  }

  /* ========================================================
     8. HALO DE LUZ QUE SIGUE AL CURSOR
     ======================================================== */
  if (punteroFino.matches && !liviano) {
    var halo = doc.createElement("div");
    halo.className = "fw-halo";
    halo.setAttribute("aria-hidden", "true");
    doc.body.appendChild(halo);

    var pidiendoHalo = false;
    var haloX = 0;
    var haloY = 0;

    window.addEventListener(
      "pointermove",
      function (evento) {
        haloX = evento.clientX;
        haloY = evento.clientY;
        raiz.classList.add("fw-halo-activo");

        if (pidiendoHalo) return;
        pidiendoHalo = true;

        animar(function () {
          halo.style.setProperty("--hx", haloX + "px");
          halo.style.setProperty("--hy", haloY + "px");
          pidiendoHalo = false;
        });
      },
      { passive: true }
    );

    doc.addEventListener("pointerleave", function () {
      raiz.classList.remove("fw-halo-activo");
    });
  }

  /* ========================================================
     9. REORDENADO ANIMADO AL FILTRAR RAZAS
     app.js pone y saca la clase "oculta"; aca lo animamos.
     ======================================================== */
  var rejilla = doc.getElementById("razas-grid");

  if (rejilla && !reducir.matches && "MutationObserver" in window) {
    var observadorFiltro = new MutationObserver(function (cambios) {
      cambios.forEach(function (cambio) {
        var tarjeta = cambio.target;

        if (!tarjeta.classList || tarjeta.classList.contains("oculta")) return;

        tarjeta.classList.remove("fw-entrando");
        void tarjeta.offsetWidth;
        tarjeta.classList.add("fw-entrando");
      });
    });

    Array.prototype.forEach.call(rejilla.querySelectorAll(".raza"), function (tarjeta) {
      observadorFiltro.observe(tarjeta, {
        attributes: true,
        attributeFilter: ["class"]
      });
    });
  }

  /* ========================================================
     10. TRANSICION SUAVE AL CAMBIAR DE DIA A NOCHE
     Usa View Transitions donde exista; si no, no hace nada.
     ======================================================== */
  var botonTema = doc.getElementById("tema");

  if (botonTema && doc.startViewTransition && !reducir.matches) {
    botonTema.addEventListener(
      "click",
      function (evento) {
        if (evento.fwTransicion) return;

        evento.preventDefault();
        evento.stopImmediatePropagation();

        doc.startViewTransition(function () {
          var clon = new MouseEvent("click", { bubbles: false });
          clon.fwTransicion = true;
          botonTema.dispatchEvent(clon);
        });
      },
      true
    );
  }

  /* ========================================================
     11. PAUSA AL CAMBIAR DE PESTAÑA
     ======================================================== */
  doc.addEventListener("visibilitychange", function () {
    if (doc.hidden) {
      raiz.classList.add("fw-pausa");

      if (idChispas) {
        window.cancelAnimationFrame(idChispas);
        idChispas = 0;
      }
    } else {
      raiz.classList.remove("fw-pausa");

      if (canvas && !idChispas && !liviano) {
        iniciarChispas();
      }
    }
  });

  /* ========================================================
     12. SI EL USUARIO ACTIVA MOVIMIENTO REDUCIDO EN VIVO
     ======================================================== */
  function alCambiarPreferencia() {
    if (!reducir.matches) return;

    raiz.classList.add("fw-liviano");

    if (idChispas) {
      window.cancelAnimationFrame(idChispas);
      idChispas = 0;
    }

    if (canvas && canvas.parentNode) {
      canvas.parentNode.removeChild(canvas);
      canvas = null;
    }
  }

  if (typeof reducir.addEventListener === "function") {
    reducir.addEventListener("change", alCambiarPreferencia);
  }
})();
