import {readFileSync} from "node:fs";
const html=readFileSync(new URL("../index.html",import.meta.url),"utf8");
const start=html.indexOf("<script>");
const end=html.indexOf("</script>",start+8);
if(start<0||end<0) throw new Error("Inline frontend script not found");
new Function(html.slice(start+8,end));
console.log("Frontend inline JavaScript syntax OK");
