(() => {
  const input = document.getElementById("reference-search");
  const results = document.getElementById("search-results");
  const status = document.getElementById("search-status");
  if (!input || !results || !status) return;

  const es = document.documentElement.lang === "es";
  const prefix = es ? "/es/" : "/";
  const normalize = (value) =>
    value
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .toLocaleLowerCase();
  const entries = [];
  let loading = true;
  let loadFailed = false;
  input.value = new URLSearchParams(location.search).get("q") || "";

  function render() {
    const query = normalize(input.value.trim());
    results.replaceChildren();
    if (loading) {
      status.textContent = es ? "Cargando búsqueda…" : "Loading search…";
      return;
    }
    if (!query) {
      status.textContent = loadFailed
        ? es
          ? "No se pudieron cargar todos los índices."
          : "Some indexes could not be loaded."
        : "";
      return;
    }
    let count = 0;
    const titles = [];
    const content = [];
    for (const item of entries) {
      if (!item.search.includes(query)) continue;
      count++;
      const bucket = item.normalizedName.includes(query) ? titles : content;
      if (bucket.length < 50) bucket.push(item);
    }
    status.textContent =
      (es ? `${count} resultados` : `${count} results`) +
      (loadFailed ? (es ? " · índice incompleto" : " · incomplete index") : "");
    const fragment = document.createDocumentFragment();
    for (const item of [...titles, ...content].slice(0, 50)) {
      const link = document.createElement("a");
      const title = document.createElement("strong");
      const detail = document.createElement("small");
      link.href = item.href;
      title.textContent = item.name;
      detail.textContent = item.detail;
      link.append(title, detail);
      fragment.append(link);
    }
    results.append(fragment);
  }

  async function load(path) {
    const response = await fetch(path);
    if (!response.ok) throw new Error(`${path}: HTTP ${response.status}`);
    return response.json();
  }

  input.addEventListener("input", render);
  render();
  Promise.allSettled([
    load("/data/reference-index.json"),
    load("/data/guide-search-index.json"),
    load("/data/engine-api-index.json"),
  ]).then(([references, guides, inventory]) => {
    for (const result of [references, guides, inventory]) {
      if (result.status === "rejected") {
        loadFailed = true;
        console.error(result.reason);
      }
    }
    if (references.status === "fulfilled") {
      for (const item of references.value)
        entries.push({
          ...item,
          href: `${prefix}${item.route}#${encodeURIComponent(item.anchor || item.name)}`,
        });
    }
    if (guides.status === "fulfilled") {
      for (const guide of guides.value)
        entries.push({
          name: es ? guide.name_es : guide.name,
          detail: es ? "Guía" : "Guide",
          searchText: `${guide.name} ${guide.name_es} ${guide.route} ${guide.text}`,
          href: `${prefix}${guide.route}`,
        });
    }
    if (inventory.status === "fulfilled") {
      for (const item of inventory.value.entries || []) {
        const slug = item.file
          .replace(/^source\//, "")
          .replace(/\.hx$/, "")
          .replaceAll("/", "-")
          .toLowerCase();
        entries.push({
          name: item.name,
          detail: `${es ? "Código fuente · sin prueba en ejecución" : "Source · runtime unverified"} · ${item.kind} · ${item.file}:${item.line}`,
          href: `${prefix}reference/source/${slug}/#${encodeURIComponent(item.name)}-${item.line}`,
        });
      }
    }
    for (const item of entries) {
      item.normalizedName = normalize(item.name);
      item.search = normalize(
        `${item.name} ${item.detail} ${item.searchText || ""}`,
      );
      delete item.searchText;
    }
    loading = false;
    render();
  });
})();
