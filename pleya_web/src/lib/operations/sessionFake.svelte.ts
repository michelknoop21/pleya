/** Een reactieve sessie voor de tests: een andere client of rol bereikt de pagina zoals in de app. */
class FakeSession {
  client = $state.raw<unknown>(null);
  admin = $state(false);
  supported = $state(true);
}

export const reactiveSession = () => new FakeSession();
