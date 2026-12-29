// Run after the native After Hours suite: node tools/verify_optional_storage_bridge.cjs <captured-native-log>
const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
assert(process.argv[2],'Pass the captured native After Hours log');
const line=fs.readFileSync(process.argv[2],'utf8').split(/\r?\n/).find(l=>l.startsWith('OPTIONAL_WEB_WRITE_SCRIPT '));
assert(line,'Native suite must emit the real production bridge expression');
const script=JSON.parse(line.slice('OPTIONAL_WEB_WRITE_SCRIPT '.length)),key='homicidal-tendencies-godot.after-hours.v1',other='homicidal-tendencies-godot.case.v2',prior='{"version":1,"seed":0,"moves":[],"retries":0}',earned='{"version":1,"seed":0,"moves":["volunteer"],"retries":0}';
const results=[];
function run(mode,expected,expectedValue,expectedWrites){
 const map=new Map([[key,prior],[other,'unrelated-prior-bytes']]);let reads=0,writes=0;
 const localStorage={getItem(k){reads++;if(mode==='deny-read')throw Error('blocked');if(mode==='deny-readback'&&reads>1)throw Error('blocked read-back');if(mode==='concurrent'&&reads>1){map.set(key,'newer-independent-record')}return map.get(k)??null;},setItem(k,v){writes++;assert.equal(k,key);if(mode==='deny-write')throw Error('quota');if(mode!=='ignored')map.set(k,v)}};
 let actual=vm.runInNewContext(script,{localStorage});assert.equal(actual,expected);assert.equal(map.get(key),expectedValue);assert.equal(map.get(other),'unrelated-prior-bytes');assert.equal(writes,expectedWrites);results.push({mode,actual,reads,writes,unrelatedPreserved:true});
}
run('normal','saved',earned,1);
run('deny-read','failed',prior,0);
run('deny-write','failed',prior,1);
run('ignored','failed',prior,1);
run('deny-readback','failed',earned,1);
run('concurrent','failed','newer-independent-record',1);
console.log(JSON.stringify({checks:results,pass:true},null,2));
