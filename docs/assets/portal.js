(() => {
  if (!document.body.hasAttribute("data-portal-home")) return;
  const spanish = document.documentElement.lang === "es";
  const counter = document.createElement("section");
  counter.className = "site-counter";
  counter.setAttribute(
    "aria-label",
    spanish ? "Contador de visitas" : "Visitor counter",
  );
  const heading = document.createElement("h2");
  heading.className = "site-counter-title";
  heading.textContent = spanish ? "Visitas" : "Page Views";
  const image = document.createElement("img");
  image.src =
    "https://count.getloli.com/@psych-plus-page?theme=booru-lisu&padding=7&offset=0&align=top&scale=1&pixelated=1&darkmode=auto&prefix=0";
  image.alt = spanish
    ? "Contador de visitas de Plus Engine"
    : "Plus Engine visitor counter";
  image.loading = "lazy";
  counter.append(heading, image);
  document.querySelector(".footer-new")?.append(counter);
})();
