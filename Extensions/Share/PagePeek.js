// Runs in the shared web page (0.2, pick 6): hands the extension the page's address, title and what the page says
// about the product — from its JSON-LD "Product" and its Open Graph tags. Nothing leaves the phone.
var PagePeek = function() {};
PagePeek.prototype = {
  run: function(args) {
    var out = { url: document.URL, title: document.title, name: "", price: "", currency: "", image: "", shop: "" };
    function meta(key) {
      var m = document.querySelector('meta[property="' + key + '"], meta[name="' + key + '"]');
      return m ? (m.getAttribute("content") || "") : "";
    }
    function first(v) { return Array.isArray(v) ? first(v[0]) : v; }
    function text(v) { v = first(v); return v === undefined || v === null ? "" : String(v); }
    function imageOf(v) { v = first(v); if (v && typeof v === "object") { v = v.url || v.contentUrl || ""; } return text(v); }
    function isProduct(n) {
      var t = n && n["@type"]; if (!t) return false;
      return (Array.isArray(t) ? t : [t]).indexOf("Product") >= 0;
    }
    function find(node, found) {
      if (!node || typeof node !== "object" || found.length) return;
      if (Array.isArray(node)) { node.forEach(function(n) { find(n, found); }); return; }
      if (isProduct(node)) { found.push(node); return; }
      if (node["@graph"]) find(node["@graph"], found);
    }
    var product = [];
    try {
      var scripts = document.querySelectorAll('script[type="application/ld+json"]');
      for (var i = 0; i < scripts.length && !product.length; i++) {
        try { find(JSON.parse(scripts[i].textContent), product); } catch (e) {}
      }
    } catch (e) {}
    if (product.length) {
      var p = product[0];
      out.name = text(p.name);
      out.image = imageOf(p.image);
      var offer = first(p.offers);
      if (offer) {
        out.price = text(offer.price !== undefined ? offer.price : (offer.lowPrice !== undefined ? offer.lowPrice : (offer.priceSpecification ? first(offer.priceSpecification).price : "")));
        out.currency = text(offer.priceCurrency || (offer.priceSpecification ? first(offer.priceSpecification).priceCurrency : ""));
      }
      if (p.brand) { out.shop = ""; }
    }
    if (!out.name) out.name = meta("og:title");
    if (!out.image) out.image = meta("og:image");
    if (!out.price) out.price = meta("product:price:amount") || meta("og:price:amount");
    if (!out.currency) out.currency = meta("product:price:currency") || meta("og:price:currency");
    out.shop = meta("og:site_name") || meta("application-name");
    try { if (out.image) out.image = new URL(out.image, document.URL).href; } catch (e) {}
    args.completionFunction(out);
  },
  finalize: function(args) {}
};
var ExtensionPreprocessingJS = new PagePeek;
