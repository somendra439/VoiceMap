// Run a locked CLI without reusing any user Firebase/Google login.
const { spawnSync } = require('node:child_process');
const path = require('node:path');
const fs = require('node:fs');
const home = path.join(__dirname, '.local');
fs.mkdirSync(home, {recursive:true});
const env = Object.fromEntries(Object.entries(process.env).filter(([key]) =>
  /^(PATH|PATHEXT|SYSTEMROOT|WINDIR|COMSPEC|JAVA_HOME|TEMP|TMP|OS|PROCESSOR_ARCHITECTURE|NUMBER_OF_PROCESSORS|LANG)$/i.test(key)));
Object.assign(env, { HOME:home, USERPROFILE:home, APPDATA:home, LOCALAPPDATA:home,
  XDG_CONFIG_HOME:home, FIREBASE_EMULATORS_PATH:path.join(home,'emulators'),
  FUNCTIONS_DISCOVERY_TIMEOUT:'60', CI:'true', FIREBASE_CLI_DISABLE_USAGE:'true', NO_UPDATE_NOTIFIER:'1',
  METADATA_SERVER_DETECTION:'none' });
const testing = process.argv[2] === 'test';
if(testing && process.env.VOICEMAP_TEST_OLLAMA==='1') env.VOICEMAP_TEST_OLLAMA='1';
const args = [require.resolve('firebase-tools/lib/bin/firebase.js'),
  testing ? 'emulators:exec' : 'emulators:start', '--project','demo-voicemap',
  '--only','auth,firestore,storage,functions'];
if (testing) args.push('node --test functions/api.test.js functions/insights.test.js');
const result = spawnSync(process.execPath,args,{env,stdio:'inherit',cwd:__dirname});
process.exitCode = result.status ?? 1;
