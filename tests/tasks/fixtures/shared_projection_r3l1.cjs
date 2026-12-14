"use strict";
const fs=require("node:fs"),cp=require("node:child_process"),path=require("node:path");
const input=JSON.parse(fs.readFileSync(0,"utf8"));
input.day="2026-12-12";
const out=cp.execFileSync(process.execPath,[path.resolve(__dirname,"../../../services/projects/task_records/shared_projection_r3l1.cjs")],
    {input:JSON.stringify(input),encoding:"utf8",timeout:10000});
process.stdout.write(out);
