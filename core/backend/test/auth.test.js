import test from 'node:test';
import assert from 'node:assert/strict';
import { hashPassword, verifyPassword, signToken, verifyToken } from '../src/auth.js';

test('hashPassword and verifyPassword round-trip', () => {
  const hash = hashPassword('S3cur3!Pass');
  assert.ok(hash.startsWith('pbkdf2$'));
  assert.equal(verifyPassword('S3cur3!Pass', hash), true);
  assert.equal(verifyPassword('wrong', hash), false);
});

test('signToken and verifyToken round-trip', () => {
  const secret = 'test-secret-32-bytes-minimum-key';
  const token = signToken({ sub: 'user-1', role: 'sec_analyst' }, secret, 60);
  const claims = verifyToken(token, secret);
  assert.equal(claims.sub, 'user-1');
  assert.equal(claims.role, 'sec_analyst');
  assert.equal(verifyToken(token, 'wrong-secret'), null);
});
