/* Feral Wars — animaciones e interacción.
   Vanilla JS, sin dependencias. Respeta prefers-reduced-motion. */

(function () {
  "use strict";
  const reduce = window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches;

  // ---------- Cielo animado (nubes + estrellas) ----------
  const nubes = document.getElementById("nubes");
  const estrellas = document.getElementById("estrellas");
  if (nubes) {
    const N = reduce ? 0 : 6;
    for (let i = 0; i < N; i++) {
      const n = document.createElement("div");
      n.className = "nube";
      n.style.top = (6 + Math.random() * 40) + "%";
      n.style.left = (-20 - Math.random() * 30) + "%";
      n.style.transform = "scale(" + (0.6 + Math.random() * 0.8) + ")";
      n.style.animationDuration = (16 + Math.random() * 14) + "s";
      n.style.animationDelay = (-Math.random() * 20) + "s";
      nubes.appendChild(n);
    }
  }
  if (estrellas) {
    const N = reduce ? 0 : 60;
    for (let i = 0; i < N; i++) {
      const e = document.createElement("div");
      e.className = "estrella";
      e.style.top = (2 + Math.random() * 60) + "%";
      e.style.left = (Math.random() * 100) + "%";
      e.style.animationDelay = (Math.random() * 3) + "s";
      estrellas.appendChild(e);
    }
  }

  // ---------- Parallax ligero del sol ----------
  const sol = document.querySelector(".sol-voxel");
  if (sol && !reduce) {
    window.addEventListener("scroll", () => {
      const y = window.scrollY;
      if (y < 900) sol.style.transform = "translateY(" + (y * 0.25) + "px) scale(" + (1 + Math.min(y, 300) / 3000) + ")";
    }, { passive: true });
  }

  // ---------- Barra con blur al bajar ----------
  const barra = document.getElementById("barra");
  const arriba = document.getElementById("arriba");
  const onScroll = () => {
    if (window.scrollY > 40) barra.classList.add("scrolled"); else barra.classList.remove("scrolled");
    if (window.scrollY > 600) arriba.classList.add("visible"); else arriba.classList.remove("visible");
  };
  window.addEventListener("scroll", onScroll, { passive: true });
  onScroll();
  if (arriba) arriba.addEventListener("click", () => window.scrollTo({ top: 0, behavior: reduce ? "auto" : "smooth" }));

  // ---------- Entrada por scroll ----------
  const observador = ("IntersectionObserver" in window) ? new IntersectionObserver((entradas) => {
    for (const e of entradas) {
      if (e.isIntersecting) {
        e.target.classList.add("visible");
        // barras de progreso
        e.target.querySelectorAll(".prog-barra i").forEach(i => {
          const a = parseInt(i.dataset.ancho || "0", 10);
          requestAnimationFrame(() => { i.style.width = a + "%"; });
        });
        observador.unobserve(e.target);
      }
    }
  }, { threshold: 0.15 }) : null;
  document.querySelectorAll("[data-animar]").forEach(s => {
    if (observador) observador.observe(s); else s.classList.add("visible");
  });

  // ---------- Día / Noche ----------
  const btnTema = document.getElementById("tema");
  const temaGuardado = localStorage.getItem("feralwars-tema");
  if (temaGuardado) document.body.dataset.tema = temaGuardado;
  if (btnTema) btnTema.addEventListener("click", () => {
    const n = document.body.dataset.tema === "dia" ? "noche" : "dia";
    document.body.dataset.tema = n;
    try { localStorage.setItem("feralwars-tema", n); } catch (e) {}
  });

  // ---------- Razas ----------
  const RAZAS = [
    // gatos
    { lado:"gatos", id:"maine_coon", nombre:"Maine Coon", clase:"Guerrero", desc:"Mandoble, embestida y rugido. Tanque ofensivo del bando felino.", icono:"M10 6l4 4h20l4-4v20a14 14 0 0 1-14 14h-4A14 14 0 0 1 10 26z" },
    { lado:"gatos", id:"esfinge", nombre:"Esfinge", clase:"Mago", desc:"Fuego, hielo, agua y rayo. Elige una rama o combínalas.", icono:"M24 4l6 10h12l-10 8 4 14-12-8-12 8 4-14-10-8h12z" },
    { lado:"gatos", id:"mau_egipcio", nombre:"Mau egipcio", clase:"Arquero", desc:"Flechas rápidas desde lejos. Vista nocturna reforzada.", icono:"M8 24 L24 8 L40 24 L24 40 Z M22 22h4v4h-4z" },
    { lado:"gatos", id:"angora", nombre:"Angora", clase:"Clérigo", desc:"Sana, escuda y resucita a sus compañeros derribados.", icono:"M22 6h4v16h16v4H26v16h-4V26H6v-4h16z" },
    { lado:"gatos", id:"gato_negro", nombre:"Gato negro", clase:"Ladrón", desc:"Sigilo, dagas gemelas y veneno. Se tira a los magos.", icono:"M8 22l16-16 4 4-8 8 12 12-4 4-12-12z" },
    { lado:"gatos", id:"siames", nombre:"Siamés", clase:"Monje", desc:"Puños rápidos, esquivar y aturdir con golpes encadenados.", icono:"M24 6l6 10h-4v8h8l8 6-10 6 2 6-10-4-10 4 2-6-10-6 8-6h8v-8h-4z" },
    { lado:"gatos", id:"gato_rubio", nombre:"Gato rubio", clase:"Callejero", desc:"Trampas, golpes bajos y familiares de la calle.", icono:"M6 24a18 18 0 0 1 36 0 10 10 0 0 1-20 0 2 2 0 0 1 4 0 6 6 0 0 0 12 0 14 14 0 0 0-28 0z" },
    // perros
    { lado:"perros", id:"mastin", nombre:"Mastín tibetano", clase:"Tanque", desc:"Escudo, rugido y provocar. Aguanta y protege a su manada.", icono:"M24 4l16 10v16L24 44 8 30V14z M24 10l10 6v10L24 36 14 26V16z" },
    { lado:"perros", id:"golden", nombre:"Golden retriever", clase:"Chamán sanador", desc:"Tótems de cura y protección. Soporte estable del grupo.", icono:"M24 4l4 10 10 2-8 7 2 11-10-5-10 5 2-11-8-7 10-2z" },
    { lado:"perros", id:"labrador", nombre:"Labrador", clase:"Brujo", desc:"Maldiciones, petrificar y perros espectrales. Counter del Gato negro.", icono:"M24 6a10 10 0 0 0-10 10v6a10 10 0 0 0 20 0v-6a10 10 0 0 0-10-10zM18 34l-2 8h4l2-8zM30 34l-2 8h4l2-8z" },
    { lado:"perros", id:"beagle", nombre:"Beagle", clase:"Rastreador", desc:"Ve invisibles, marca al enemigo y debilita sus defensas.", icono:"M24 8a14 14 0 0 1 14 14 6 6 0 0 1-12 0 2 2 0 0 0-4 0 6 6 0 0 1-12 0A14 14 0 0 1 24 8z" },
    { lado:"perros", id:"rottweiler", nombre:"Rottweiler", clase:"Berserker", desc:"Furia y daño masivo en cuerpo a cuerpo. Mientras más daño, más golpea.", icono:"M10 18l4-8 10 6 10-6 4 8-8 14H18z" },
    { lado:"perros", id:"pastor", nombre:"Pastor alemán", clase:"Guardián", desc:"Aura de defensa para su manada. Órdenes que posicionan al grupo.", icono:"M24 4l18 10v14a18 18 0 0 1-36 0V14zM24 10 12 16v10a12 12 0 0 0 24 0V16z" },
    { lado:"perros", id:"husky", nombre:"Husky siberiano", clase:"Explorador", desc:"Velocidad alta y arco corto. Acosa, dispara y se va.", icono:"M24 4l6 6-2 4 10 2-6 6 4 10-10-2-2 6-6-6-10 2 4-10-6-6 10-2-2-4z" },
  ];
  const grid = document.getElementById("razas-grid");
  if (grid) {
    const html = RAZAS.map(r => `
      <article class="raza" data-lado="${r.lado}" tabindex="0" aria-label="${r.nombre}, ${r.clase}">
        <div class="avatar"><svg viewBox="0 0 48 48" width="40" height="40" fill="currentColor"><path d="${r.icono}"/></svg></div>
        <div class="clase">${r.clase}</div>
        <h3>${r.nombre}</h3>
        <p>${r.desc}</p>
        <span class="insignia" aria-hidden="true">${r.lado === "gatos" ? "🐾" : "🐾"}</span>
      </article>
    `).join("");
    grid.innerHTML = html;

    // Tilt 3D con mouse (solo con hover real)
    if (!reduce && matchMedia("(hover: hover)").matches) {
      grid.querySelectorAll(".raza").forEach(card => {
        card.addEventListener("mousemove", (e) => {
          const r = card.getBoundingClientRect();
          const mx = ((e.clientX - r.left) / r.width) * 100;
          const my = ((e.clientY - r.top) / r.height) * 100;
          const rx = ((e.clientY - r.top) / r.height - 0.5) * -6;
          const ry = ((e.clientX - r.left) / r.width - 0.5) * 6;
          card.style.setProperty("--mx", mx + "%");
          card.style.setProperty("--my", my + "%");
          card.style.transform = `translateY(-4px) perspective(600px) rotateX(${rx}deg) rotateY(${ry}deg)`;
        });
        card.addEventListener("mouseleave", () => { card.style.transform = ""; });
      });
    }
  }

  // ---------- Filtro de razas ----------
  document.querySelectorAll(".filtro").forEach(b => {
    b.addEventListener("click", () => {
      document.querySelectorAll(".filtro").forEach(x => { x.classList.remove("activo"); x.setAttribute("aria-selected", "false"); });
      b.classList.add("activo"); b.setAttribute("aria-selected", "true");
      const f = b.dataset.filtro;
      document.querySelectorAll(".raza").forEach(r => {
        const mostrar = f === "todas" || r.dataset.lado === f;
        r.style.display = mostrar ? "" : "none";
      });
    });
  });

})();
