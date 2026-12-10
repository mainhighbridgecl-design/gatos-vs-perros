(function () {
  "use strict";

  var documento = document;
  var cuerpo = documento.body;
  var reducirMovimiento = window.matchMedia("(prefers-reduced-motion: reduce)");

  /* ========================================================
     1. TEMA DÍA / NOCHE
     ======================================================== */
  var CLAVE_TEMA = "fw-tema";
  var botonTema = documento.getElementById("tema");

  function normalizarTema(valor) {
    if (valor === "día" || valor === "day") return "dia";
    if (valor === "noche" || valor === "night") return "noche";
    return valor === "dia" ? "dia" : "noche";
  }

  function aplicarTema(tema, guardar) {
    tema = normalizarTema(tema);
    cuerpo.setAttribute("data-tema", tema);

    if (botonTema) {
      var siguiente = tema === "noche" ? "día" : "noche";
      botonTema.setAttribute("aria-label", "Cambiar a modo " + siguiente);
      botonTema.setAttribute("title", "Cambiar a modo " + siguiente);
      botonTema.setAttribute("aria-pressed", tema === "dia" ? "true" : "false");
    }

    if (guardar) {
      try {
        window.localStorage.setItem(CLAVE_TEMA, tema);
      } catch (_error) {
        /* La página sigue funcionando si localStorage está bloqueado. */
      }
    }
  }

  var temaInicial = cuerpo.getAttribute("data-tema") || "noche";

  try {
    temaInicial = window.localStorage.getItem(CLAVE_TEMA) || temaInicial;
  } catch (_error) {
    /* Mantener el tema del HTML. */
  }

  aplicarTema(temaInicial, false);

  if (botonTema) {
    botonTema.addEventListener("click", function () {
      var actual = cuerpo.getAttribute("data-tema");
      aplicarTema(actual === "noche" ? "dia" : "noche", true);
    });
  }

  /* ========================================================
     2. MENÚ MÓVIL
     ======================================================== */
  var hamburguesa = documento.getElementById("hamburguesa");
  var menu = documento.getElementById("menu");

  function estadoMenu(abierto) {
    if (!hamburguesa || !menu) return;

    menu.classList.toggle("abierto", abierto);
    hamburguesa.setAttribute("aria-expanded", abierto ? "true" : "false");
    hamburguesa.setAttribute("aria-label", abierto ? "Cerrar menú" : "Abrir menú");
    cuerpo.classList.toggle("menu-abierto", abierto);
  }

  if (hamburguesa && menu) {
    hamburguesa.addEventListener("click", function () {
      estadoMenu(!menu.classList.contains("abierto"));
    });

    menu.addEventListener("click", function (evento) {
      if (evento.target.closest("a")) estadoMenu(false);
    });

    documento.addEventListener("keydown", function (evento) {
      if (evento.key === "Escape" && menu.classList.contains("abierto")) {
        estadoMenu(false);
        hamburguesa.focus();
      }
    });

    documento.addEventListener("click", function (evento) {
      if (
        menu.classList.contains("abierto") &&
        !menu.contains(evento.target) &&
        !hamburguesa.contains(evento.target)
      ) {
        estadoMenu(false);
      }
    });

    window.addEventListener("resize", function () {
      if (window.innerWidth >= 900) estadoMenu(false);
    });
  }

  /* ========================================================
     3. BARRA AL BAJAR Y BOTÓN VOLVER ARRIBA
     ======================================================== */
  var barra = documento.getElementById("barra");
  var botonArriba = documento.getElementById("arriba");
  var esperandoScroll = false;

  function actualizarScroll() {
    var desplazamiento = window.scrollY || documento.documentElement.scrollTop;

    if (barra) barra.classList.toggle("scrolled", desplazamiento > 20);
    if (botonArriba) botonArriba.classList.toggle("visible", desplazamiento > 520);

    esperandoScroll = false;
  }

  function alHacerScroll() {
    if (esperandoScroll) return;
    esperandoScroll = true;
    window.requestAnimationFrame(actualizarScroll);
  }

  window.addEventListener("scroll", alHacerScroll, { passive: true });
  actualizarScroll();

  if (botonArriba) {
    botonArriba.addEventListener("click", function () {
      window.scrollTo({
        top: 0,
        behavior: reducirMovimiento.matches ? "auto" : "smooth"
      });
    });
  }

  /* ========================================================
     4. ANIMACIONES AL ENTRAR EN PANTALLA
     ======================================================== */
  var revelables = Array.prototype.slice.call(
    documento.querySelectorAll("[data-revelar]")
  );

  if (!("IntersectionObserver" in window) || reducirMovimiento.matches) {
    revelables.forEach(function (elemento) {
      elemento.classList.add("visible");
    });
  } else {
    var observador = new IntersectionObserver(
      function (entradas, instancia) {
        entradas.forEach(function (entrada) {
          if (!entrada.isIntersecting) return;
          entrada.target.classList.add("visible");
          instancia.unobserve(entrada.target);
        });
      },
      {
        root: null,
        rootMargin: "0px 0px -8% 0px",
        threshold: 0.12
      }
    );

    revelables.forEach(function (elemento) {
      observador.observe(elemento);
    });
  }

  /* ========================================================
     5. ESTRELLAS DEL HERO
     ======================================================== */
  var cieloEstrellas = documento.querySelector(".estrellas");

  if (cieloEstrellas) {
    var totalEstrellas = window.innerWidth < 600 ? 34 : 58;
    var fragmentoEstrellas = documento.createDocumentFragment();

    for (var i = 0; i < totalEstrellas; i += 1) {
      var estrella = documento.createElement("i");
      estrella.className = "estrella";
      estrella.setAttribute("aria-hidden", "true");
      estrella.style.left = (3 + Math.random() * 94).toFixed(2) + "%";
      estrella.style.top = (5 + Math.random() * 66).toFixed(2) + "%";
      estrella.style.setProperty("--tam", (1 + Math.random() * 2.2).toFixed(1) + "px");
      estrella.style.setProperty("--duracion", (1.8 + Math.random() * 3.2).toFixed(2) + "s");
      estrella.style.setProperty("--espera", (-Math.random() * 4).toFixed(2) + "s");
      fragmentoEstrellas.appendChild(estrella);
    }

    cieloEstrellas.appendChild(fragmentoEstrellas);
  }

  /* ========================================================
     6. FILTRO DE RAZAS
     ======================================================== */
  var filtros = Array.prototype.slice.call(
    documento.querySelectorAll("[data-filtro]")
  );
  var razas = Array.prototype.slice.call(
    documento.querySelectorAll(".razas-grid .raza")
  );

  function filtrarRazas(filtro) {
    razas.forEach(function (raza) {
      var visible = filtro === "todas" || raza.classList.contains(filtro);
      raza.classList.toggle("oculta", !visible);
      raza.setAttribute("aria-hidden", visible ? "false" : "true");

      if (!visible) {
        raza.style.transform = "";
      }
    });

    filtros.forEach(function (boton) {
      var activo = boton.getAttribute("data-filtro") === filtro;
      boton.classList.toggle("activo", activo);
      boton.setAttribute("aria-pressed", activo ? "true" : "false");
    });
  }

  filtros.forEach(function (boton) {
    boton.addEventListener("click", function () {
      filtrarRazas(boton.getAttribute("data-filtro") || "todas");
    });
  });

  /* ========================================================
     7. TILT 3D EN TARJETAS
     Solo con mouse preciso y movimiento permitido.
     ======================================================== */
  var permiteTilt =
    !reducirMovimiento.matches &&
    window.matchMedia("(hover: hover) and (pointer: fine)").matches;

  if (permiteTilt) {
    Array.prototype.forEach.call(
      documento.querySelectorAll("[data-tilt]"),
      function (tarjeta) {
        tarjeta.addEventListener("pointermove", function (evento) {
          if (tarjeta.classList.contains("oculta")) return;

          var caja = tarjeta.getBoundingClientRect();
          var x = (evento.clientX - caja.left) / caja.width;
          var y = (evento.clientY - caja.top) / caja.height;
          var giroY = (x - 0.5) * 8;
          var giroX = (0.5 - y) * 7;

          tarjeta.style.transform =
            "perspective(850px) rotateX(" +
            giroX.toFixed(2) +
            "deg) rotateY(" +
            giroY.toFixed(2) +
            "deg) translateY(-3px)";
        });

        tarjeta.addEventListener("pointerleave", function () {
          tarjeta.style.transform = "";
        });

        tarjeta.addEventListener("pointercancel", function () {
          tarjeta.style.transform = "";
        });
      }
    );
  }

  /* ========================================================
     8. VISOR DE CAPTURAS
     ======================================================== */
  var botonesFoto = Array.prototype.slice.call(
    documento.querySelectorAll(".galeria .foto")
  );
  var visor = documento.getElementById("visor");
  var visorImagen = documento.getElementById("visor-img");
  var visorPie = documento.getElementById("visor-pie");
  var visorCerrar = documento.getElementById("visor-cerrar");
  var visorAnterior = documento.getElementById("visor-ant");
  var visorSiguiente = documento.getElementById("visor-sig");
  var indiceVisor = 0;
  var focoAntesDelVisor = null;

  function mostrarFoto(indice) {
    if (!botonesFoto.length || !visorImagen || !visorPie) return;

    indiceVisor = (indice + botonesFoto.length) % botonesFoto.length;

    var boton = botonesFoto[indiceVisor];
    var miniatura = boton.querySelector("img");
    var ruta = boton.getAttribute("data-src") ||
      (miniatura ? miniatura.getAttribute("src") : "");
    var pie = boton.getAttribute("data-pie") ||
      (miniatura ? miniatura.getAttribute("alt") : "");

    visorImagen.setAttribute("src", ruta);
    visorImagen.setAttribute("alt", pie);
    visorPie.textContent = pie;
  }

  function abrirVisor(indice, disparador) {
    if (!visor) return;

    focoAntesDelVisor = disparador || documento.activeElement;
    mostrarFoto(indice);
    visor.hidden = false;
    cuerpo.classList.add("visor-abierto");

    window.requestAnimationFrame(function () {
      if (visorCerrar) visorCerrar.focus();
    });
  }

  function cerrarVisor() {
    if (!visor || visor.hidden) return;

    visor.hidden = true;
    cuerpo.classList.remove("visor-abierto");

    if (visorImagen) {
      visorImagen.setAttribute("src", "");
      visorImagen.setAttribute("alt", "");
    }

    if (focoAntesDelVisor && typeof focoAntesDelVisor.focus === "function") {
      focoAntesDelVisor.focus();
    }
  }

  botonesFoto.forEach(function (boton, indice) {
    boton.addEventListener("click", function () {
      abrirVisor(indice, boton);
    });
  });

  if (visorCerrar) {
    visorCerrar.addEventListener("click", cerrarVisor);
  }

  if (visorAnterior) {
    visorAnterior.addEventListener("click", function () {
      mostrarFoto(indiceVisor - 1);
    });
  }

  if (visorSiguiente) {
    visorSiguiente.addEventListener("click", function () {
      mostrarFoto(indiceVisor + 1);
    });
  }

  if (visor) {
    visor.addEventListener("click", function (evento) {
      if (evento.target === visor) cerrarVisor();
    });
  }

  documento.addEventListener("keydown", function (evento) {
    if (!visor || visor.hidden) return;

    if (evento.key === "Escape") {
      evento.preventDefault();
      cerrarVisor();
      return;
    }

    if (evento.key === "ArrowLeft") {
      evento.preventDefault();
      mostrarFoto(indiceVisor - 1);
      return;
    }

    if (evento.key === "ArrowRight") {
      evento.preventDefault();
      mostrarFoto(indiceVisor + 1);
      return;
    }

    if (evento.key === "Tab") {
      var controles = Array.prototype.slice.call(
        visor.querySelectorAll("button:not([disabled])")
      );

      if (!controles.length) return;

      var primero = controles[0];
      var ultimo = controles[controles.length - 1];

      if (evento.shiftKey && documento.activeElement === primero) {
        evento.preventDefault();
        ultimo.focus();
      } else if (!evento.shiftKey && documento.activeElement === ultimo) {
        evento.preventDefault();
        primero.focus();
      }
    }
  });

  /* ========================================================
     9. EMBLEMA DE RESPALDO SI FALLA UNA IMAGEN
     ======================================================== */
  var FORMA_GATO =
    "M9 8l6 5h18l6-5v19a13 13 0 0 1-13 13h-4A13 13 0 0 1 9 27z";
  var FORMA_PERRO =
    "M9 5l6 4h18l6-4v21a14 14 0 0 1-14 14h-2A14 14 0 0 1 9 26zM9 19l-4 8h5zM39 19l4 8h-5z";

  function crearSVGEmblema(bando, tamano) {
    var espacioSVG = "http://www.w3.org/2000/svg";
    var svg = documento.createElementNS(espacioSVG, "svg");
    var figura = documento.createElementNS(espacioSVG, "path");
    var ojoIzquierdo = documento.createElementNS(espacioSVG, "circle");
    var ojoDerecho = documento.createElementNS(espacioSVG, "circle");

    svg.setAttribute("viewBox", "0 0 48 48");
    svg.setAttribute("width", String(tamano));
    svg.setAttribute("height", String(tamano));
    svg.setAttribute("aria-hidden", "true");
    svg.setAttribute("focusable", "false");

    figura.setAttribute("d", bando === "perros" ? FORMA_PERRO : FORMA_GATO);
    figura.setAttribute("fill", "rgba(255,255,255,.9)");

    ojoIzquierdo.setAttribute("cx", "19");
    ojoIzquierdo.setAttribute("cy", "24");
    ojoIzquierdo.setAttribute("r", "2.4");
    ojoIzquierdo.setAttribute("fill", "#17121b");

    ojoDerecho.setAttribute("cx", "29");
    ojoDerecho.setAttribute("cy", "24");
    ojoDerecho.setAttribute("r", "2.4");
    ojoDerecho.setAttribute("fill", "#17121b");

    svg.appendChild(figura);
    svg.appendChild(ojoIzquierdo);
    svg.appendChild(ojoDerecho);

    return svg;
  }

  function reemplazarPorEmblema(imagen) {
    if (!imagen || imagen.dataset.fallback === "1" || !imagen.parentNode) return;

    imagen.dataset.fallback = "1";

    var tarjetaRaza = imagen.closest(".raza");
    var bando = "";

    if (tarjetaRaza) {
      bando = tarjetaRaza.classList.contains("perros") ? "perros" : "gatos";
    }

    var caja = documento.createElement("span");
    var clasesImagen = imagen.className ? String(imagen.className) : "";

    caja.className =
      "emblema " +
      (bando || "marca") +
      (clasesImagen ? " " + clasesImagen : "");

    caja.setAttribute("role", "img");
    caja.setAttribute("aria-label", imagen.getAttribute("alt") || "Feral Wars");

    caja.appendChild(crearSVGEmblema(bando, tarjetaRaza ? 58 : 34));

    if (tarjetaRaza) {
      var nombre = documento.createElement("b");
      nombre.textContent = imagen.getAttribute("alt") || "Raza";
      caja.appendChild(nombre);
    }

    imagen.parentNode.replaceChild(caja, imagen);
  }

  var imagenesConRespaldo = documento.querySelectorAll(
    'img[src^="/img/razas/"], .hero-icono, .marca-img'
  );

  Array.prototype.forEach.call(imagenesConRespaldo, function (imagen) {
    imagen.addEventListener("error", function () {
      reemplazarPorEmblema(imagen);
    });

    if (imagen.complete && imagen.naturalWidth === 0) {
      reemplazarPorEmblema(imagen);
    }
  });

  /* ========================================================
     10. RESALTADO DE PÁGINA ACTIVA
     ======================================================== */
  function normalizarRuta(ruta) {
    if (!ruta) return "/";

    var limpia = ruta.split("?")[0].split("#")[0];

    if (limpia.length > 1 && limpia.charAt(limpia.length - 1) === "/") {
      limpia = limpia.slice(0, -1);
    }

    limpia = limpia.replace(/\.html$/, "");

    return limpia || "/";
  }

  var rutaActual = normalizarRuta(window.location.pathname);

  Array.prototype.forEach.call(
    documento.querySelectorAll(".menu a, .pie a"),
    function (enlace) {
      var href = enlace.getAttribute("href");

      if (
        !href ||
        href.indexOf("mailto:") === 0 ||
        href.indexOf("http://") === 0 ||
        href.indexOf("https://") === 0
      ) {
        return;
      }

      var url;

      try {
        url = new URL(href, window.location.origin);
      } catch (_error) {
        return;
      }

      var rutaEnlace = normalizarRuta(url.pathname);
      var tieneAncla = Boolean(url.hash);

      if (rutaEnlace === rutaActual && !tieneAncla) {
        enlace.setAttribute("aria-current", "page");
      } else if (enlace.getAttribute("aria-current") === "page" && tieneAncla) {
        enlace.removeAttribute("aria-current");
      }
    }
  );

  /* ========================================================
     11. ENLACES INTERNOS Y FOCO ACCESIBLE
     ======================================================== */
  Array.prototype.forEach.call(
    documento.querySelectorAll('a[href^="#"]:not([href="#"])'),
    function (enlace) {
      enlace.addEventListener("click", function (evento) {
        var selector = enlace.getAttribute("href");
        var destino;

        try {
          destino = documento.querySelector(selector);
        } catch (_error) {
          destino = null;
        }

        if (!destino) return;

        evento.preventDefault();

        destino.scrollIntoView({
          behavior: reducirMovimiento.matches ? "auto" : "smooth",
          block: "start"
        });

        if (!destino.hasAttribute("tabindex")) {
          destino.setAttribute("tabindex", "-1");
          destino.addEventListener(
            "blur",
            function () {
              destino.removeAttribute("tabindex");
            },
            { once: true }
          );
        }

        window.setTimeout(
          function () {
            destino.focus({ preventScroll: true });
          },
          reducirMovimiento.matches ? 0 : 450
        );

        if (window.history && window.history.replaceState) {
          window.history.replaceState(null, "", selector);
        }
      });
    }
  );
})();
