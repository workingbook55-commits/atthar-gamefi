import {readFileSync} from "node:fs";
const html=readFileSync(new URL("../index.html",import.meta.url),"utf8");
const scripts=[...html.matchAll(/<script>([\\s\\S]*?)<\\/script>/g)];
if(!scripts.length) throw new Error("No inline frontend script found");
for(const [,source] of scripts) new Function(source);
console.log("Frontend inline JavaScript syntax OK");
