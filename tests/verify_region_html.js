// Run the unmodified reference verify() against real generated 14-field exports.
const fs = require('fs');
const vm = require('vm');
const crypto = require('crypto');
const path = require('path');
const html = fs.readFileSync(process.argv[2]);
const digest = crypto.createHash('sha256').update(html).digest('hex');
if (digest !== '53fdeb0aa508dbacfe8348539a29781776bdefecd49db27f46a9bf37fd219d2a') throw Error('Reference hash mismatch');
const script = html.toString().split('<script>')[1].split('</script>')[0].split('// 事件')[0];
const context = vm.createContext({});
vm.runInContext(script, context, {timeout:1000});
const names = {'iPhone15,2':'iPhone 14 Pro', 'iPhone16,2':'iPhone 15 Pro Max'};
let passed = 0, rejected = 0;
for (const scheme of ['rootless','roothide']) {
  const cases = JSON.parse(fs.readFileSync(path.join(__dirname,'../.build/region-tests',scheme+'-html-cases.json')));
  for (const entry of cases) {
    Object.assign(context, {testLine:entry.line, testDevice:names[entry.product], testRegion:entry.region});
    const actual = vm.runInContext('verify(testLine,testDevice,testRegion)', context, {timeout:1000});
    if (actual !== entry.expected) throw Error(JSON.stringify({scheme,entry,actual}));
    if (actual) passed++; else rejected++;
  }
}
console.log(`HTML_REFERENCE accepted=${passed} rejected=${rejected} failures=0 exact_verify_function=true sha256=${digest}`);
