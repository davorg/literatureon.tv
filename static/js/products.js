"use strict";

async function showProducts(sidebar) {
  let index;
  try {
    const response = await fetch("/data/products.json");
    if (!response.ok) return;
    index = await response.json();
  } catch {
    return;
  }

  const candidates = index?.[sidebar.dataset.productPath];
  if (!Array.isArray(candidates)) return;

  const products = candidates.filter(asin => typeof asin === "string" && /^[A-Z0-9]{10}$/.test(asin));
  const count = Math.min(3, products.length);
  if (count === 0) return;

  const template = sidebar.querySelector("template");
  const cards = document.createDocumentFragment();
  for (let i = 0; i < count; i += 1) {
    const selected = i + Math.floor(Math.random() * (products.length - i));
    [products[i], products[selected]] = [products[selected], products[i]];

    const asin = products[i];
    const card = template.content.cloneNode(true);
    card.querySelector("a").href = `https://www.amazon.co.uk/dp/${asin}/?tag=davblog-20`;
    const image = card.querySelector("img");
    image.src = `https://images-na.ssl-images-amazon.com/images/P/${asin}.01.MZZZZZZZ.jpg`;
    image.alt = `Amazon product ${asin}`;
    cards.append(card);
  }

  sidebar.append(cards);
  sidebar.hidden = false;
}

const productSidebar = document.querySelector("[data-product-path]");
if (productSidebar) showProducts(productSidebar);
