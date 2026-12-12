// Grava um arquivo de Resources/js e aplica nele a tradução para o inglês das mensagens que o
// runtime mostra (tools/bilingual/<arquivo>.patch). O original só fala português; o patch
// acrescenta o ramo em inglês, escolhido em tempo de execução por __LANG ou Engine.setLang.
// Se o original mudar e o patch não encaixar, o patch falha e nada fica pela metade.
//
// Para mudar uma mensagem: edite Resources/js/<arquivo> e regenere o patch com
//   node tools/write-js.mjs --diff <arquivo>
import { writeFileSync, existsSync, mkdtempSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');

export function writeJs(name, original) {
  // Modo --diff: só guarda o original, sem tocar no arquivo que está sendo editado.
  if (process.env.ORIGINAL_JS_DIR) {
    writeFileSync(join(process.env.ORIGINAL_JS_DIR, name), original);
    return;
  }
  const target = join(root, 'Resources/js', name);
  writeFileSync(target, original);
  const patch = join(root, 'tools/bilingual', name + '.patch');
  if (existsSync(patch)) execFileSync('patch', ['-s', '--no-backup-if-mismatch', target, patch], { stdio: 'inherit' });
}

// `--diff <arquivo>`: refaz o patch comparando o original extraído com o arquivo atual.
if (process.argv[2] === '--diff') {
  const name = process.argv[3];
  const extractor = name === 'guide-engine.js' ? 'extract-guide.mjs' : 'extract-playground.mjs';
  const scratch = mkdtempSync(join(tmpdir(), 'parsers-js-'));
  execFileSync('node', [join(root, 'tools', extractor)], { stdio: 'inherit', env: { ...process.env, ORIGINAL_JS_DIR: scratch } });
  const out = join(root, 'tools/bilingual', name + '.patch');
  try {
    execFileSync('diff', ['-u', '--label', 'a/' + name, '--label', 'b/' + name, join(scratch, name), join(root, 'Resources/js', name)]);
    console.log(`${name}: igual ao original, nenhum patch`);
  } catch (e) {
    if (e.status !== 1) throw e;
    writeFileSync(out, e.stdout);
    console.log(`gravado ${out}`);
  }
}
