// Runs in the shared web page (0.2, pick 6): hands the extension the page's address, title and what the page says
// about the product. Lane `intake` fills in the product reading.
var PagePeek = function() {};
PagePeek.prototype = {
  run: function(args) { args.completionFunction({ url: document.URL, title: document.title }); },
  finalize: function(args) {}
};
var ExtensionPreprocessingJS = new PagePeek;
