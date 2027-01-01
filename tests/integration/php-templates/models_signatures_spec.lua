local signatures = require("laravel.php-templates.models_signatures")

local function run_php(fixture)
  local file = vim.fn.tempname() .. ".php"
  vim.fn.writefile(vim.split("<?php\n" .. signatures .. "\n" .. fixture, "\n"), file)

  local result = vim.system({ "php", file }, { text = true }):wait()
  vim.fn.delete(file)

  assert.equals(0, result.code, result.stderr or "")
  assert.is_not_nil(result.stdout)

  return vim.json.decode(result.stdout)
end

describe("builder signature helpers", function()
  it("keeps nested @return types intact", function()
    local result = run_php([==[
class ReturnTypeFixture
{
    /** @return \Illuminate\Support\Collection<int, \stdClass> */
    public function generic() {}

    /** @return int<0, max> */
    public function range() {}

    /** @return array{\DateTimeInterface, \DateTimeInterface} */
    public function shape() {}

    /** @return bool Whether the query was executed */
    public function described() {}

    /** @return $this */
    public function fluent() {}

    /** @return static */
    public function fluentStatic() {}

    /**
     * @return
     *     \DateTimeInterface
     */
    public function emptyReturn() {}

    public function noDocblock() {}
}

$reflection = new ReflectionClass(ReturnTypeFixture::class);

$result = [];
foreach (['generic', 'range', 'shape', 'described', 'fluent', 'fluentStatic', 'emptyReturn', 'noDocblock'] as $method) {
    $result[$method] = laravel_nvim_builder_return_type($reflection->getMethod($method));
}

echo json_encode($result, JSON_THROW_ON_ERROR);
]==])

    assert.same({
      generic = "\\Illuminate\\Support\\Collection<int, \\stdClass>",
      range = "int<0, max>",
      shape = "array{\\DateTimeInterface, \\DateTimeInterface}",
      described = "bool",
      fluent = "$this",
      fluentStatic = "static",
      emptyReturn = vim.NIL,
      noDocblock = vim.NIL,
    }, result)
  end)

  it("renders parameter defaults and variadic markers", function()
    local result = run_php([==[
class ParameterFixture
{
    public function where($column, $operator = null, $value = null, $boolean = 'and') {}

    public function variadic(string $prefix, string ...$values) {}

    public function defaults(int $limit = 10, float $ratio = 1.5, bool $flag = true, array $columns = ['*'], string $label = "it's") {}
}

$reflection = new ReflectionClass(ParameterFixture::class);

$result = [];
foreach (['where', 'variadic', 'defaults'] as $method) {
    $result[$method] = array_map(
        'laravel_nvim_builder_parameter',
        $reflection->getMethod($method)->getParameters()
    );
}

echo json_encode($result, JSON_THROW_ON_ERROR);
]==])

    assert.same({
      where = { "$column", "$operator = null", "$value = null", "$boolean = 'and'" },
      variadic = { "string $prefix", "string ...$values" },
      defaults = {
        "int $limit = 10",
        "float $ratio = 1.5",
        "bool $flag = true",
        "array $columns = []",
        "string $label = 'it\\'s'",
      },
    }, result)
  end)

  it("renders reflected types with qualified class names", function()
    local result = run_php([==[
class TypeFixture
{
    public function types(?int $a, ?DateTime $b, DateTime|string|null $c, Countable&Traversable $d, array &$e) {}

    public function union(): DateTime|false {}
}

$reflection = new ReflectionClass(TypeFixture::class);

echo json_encode([
    'params' => array_map('laravel_nvim_builder_parameter', $reflection->getMethod('types')->getParameters()),
    'return' => laravel_nvim_builder_return_type($reflection->getMethod('union')),
], JSON_THROW_ON_ERROR);
]==])

    assert.same({
      params = {
        "?int $a",
        "?\\DateTime $b",
        "\\DateTime|string|null $c",
        "\\Countable&\\Traversable $d",
        "array &$e",
      },
      ["return"] = "\\DateTime|false",
    }, result)
  end)

  it("reads the type from a docblock @return tag", function()
    local result = run_php([==[
class TagWithTypeStub
{
    public function getType()
    {
        return new class {
            public function __toString(): string
            {
                return 'bool';
            }
        };
    }

    public function __toString(): string
    {
        return 'bool Whether the query was executed';
    }
}

echo json_encode([
    'present' => laravel_nvim_docblock_tag_return(['$this']),
    'missing' => laravel_nvim_docblock_tag_return([]),
    'typed' => laravel_nvim_docblock_tag_return([new TagWithTypeStub()]),
], JSON_THROW_ON_ERROR);
]==])

    assert.same({ present = "$this", missing = vim.NIL, typed = "bool" }, result)
  end)

  describe("with phpDocumentor", function()
    -- Mirrors the phpDocumentor API used by the template: the real factory
    -- rejects empty docblocks, and malformed tags have no type or variable name.
    local stubs = [==[
class ParamTagStub
{
    public function __construct(private string $name, private ?string $type) {}

    public function getVariableName(): string { return $this->name; }

    public function getType() { return $this->type; }

    public function __toString(): string { return trim($this->type . ' $' . $this->name); }
}

class InvalidTagStub
{
    public function __toString(): string { return 'not a valid param'; }
}

class FactoryStub
{
    public function __construct(private array $tags) {}

    public function create($comment)
    {
        if (!is_string($comment) || $comment === '') {
            throw new InvalidArgumentException('Expected a non-empty docblock');
        }

        return new class($this->tags) {
            public function __construct(private array $tags) {}

            public function getTagsByName(string $name): array { return $this->tags[$name] ?? []; }
        };
    }
}
]==]

    it("combines reflected parameters with docblock types", function()
      local result = run_php(stubs .. [==[
class BuilderFixture
{
    /** documented */
    public function where($column, $operator = null, $value = null, $boolean = 'and') {}

    /** no param tags */
    public function update(array $values) {}

    /** tags out of order, incomplete, unknown and malformed */
    public function partial(int $limit, $untyped, string ...$values) {}
}

function signature(string $method, array $tags): array
{
    return laravel_nvim_method_signature(new ReflectionMethod(BuilderFixture::class, $method), new FactoryStub($tags));
}

echo json_encode([
    'where' => signature('where', [
        'param' => [
            new ParamTagStub('column', '\Closure|string|array'),
            new ParamTagStub('operator', 'mixed'),
            new ParamTagStub('value', 'mixed'),
            new ParamTagStub('boolean', 'string'),
        ],
        'return' => ['$this'],
    ]),
    'update' => signature('update', ['return' => ['int']]),
    'partial' => signature('partial', [
        'param' => [
            new InvalidTagStub(),
            new ParamTagStub('values', 'non-empty-string'),
            new ParamTagStub('limit', null),
            new ParamTagStub('removed', 'int'),
        ],
    ]),
], JSON_THROW_ON_ERROR);
]==])

      assert.same({
        where = {
          {
            "\\Closure|string|array $column",
            "mixed $operator = null",
            "mixed $value = null",
            "string $boolean = 'and'",
          },
          "$this",
        },
        update = { { "array $values" }, "int" },
        partial = { { "int $limit", "$untyped", "non-empty-string ...$values" }, vim.NIL },
      }, result)
    end)

    it("uses reflection for methods without a doc comment", function()
      local result = run_php(stubs .. [==[
class UndocumentedFixture
{
    public function find(int $id, $columns = ['*']): bool {}
}

$method = new ReflectionMethod(UndocumentedFixture::class, 'find');

echo json_encode([
    'factory' => laravel_nvim_method_signature($method, new FactoryStub([])),
    'noFactory' => laravel_nvim_method_signature($method, null),
], JSON_THROW_ON_ERROR);
]==])

      local expected = { { "int $id", "$columns = []" }, "bool" }
      assert.same({ factory = expected, noFactory = expected }, result)
    end)
  end)
end)
