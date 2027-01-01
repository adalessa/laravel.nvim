<?php

// Minimal stand-ins for the Laravel, Livewire and Symfony APIs used by the
// views template, so the template can run without installing any dependency.
// Usage: php <file> <project root> <livewire major version>

namespace {
    define('FIXTURE_ROOT', realpath($argv[1]));
    define('FIXTURE_LIVEWIRE', (int) $argv[2]);

    class Collection implements JsonSerializable, IteratorAggregate
    {
        public function __construct(protected array $items = []) {}

        public function getIterator(): Iterator { return new ArrayIterator($this->items); }
        public function jsonSerialize(): mixed { return $this->items; }
        public function all() { return $this->items; }
        public function values() { return new static(array_values($this->items)); }
        public function pipe(callable $fn) { return $fn($this); }

        public function map(callable $fn)
        {
            $keys = array_keys($this->items);

            return new static(array_combine($keys, array_map($fn, $this->items, $keys)));
        }

        public function flatMap(callable $fn)
        {
            return (new static())->merge(...$this->map($fn)->values()->all());
        }

        public function merge(...$others)
        {
            return new static(array_merge(
                $this->items,
                ...array_map(fn($other) => $other instanceof self ? $other->all() : $other, $others),
            ));
        }

        public function filter(callable $fn)
        {
            return new static(array_filter($this->items, $fn, ARRAY_FILTER_USE_BOTH));
        }

        public function whereNotNull() { return $this->filter(fn($item) => $item !== null); }

        public function partition(callable $fn)
        {
            return [$this->filter($fn), $this->filter(fn($item) => !$fn($item))];
        }

        public function sortBy(string $key)
        {
            $items = $this->items;
            uasort($items, fn($a, $b) => strnatcmp($a[$key], $b[$key]));

            return new static($items);
        }

        public function unique(string|callable|null $by = null)
        {
            $seen = [];

            return $this->filter(function ($item) use ($by, &$seen) {
                $id = match (true) {
                    $by === null => $item,
                    is_string($by) => $item[$by],
                    default => $by($item),
                };

                if (in_array($id, $seen)) {
                    return false;
                }

                $seen[] = $id;

                return true;
            });
        }

        public function firstWhere(callable $fn) { return $this->filter($fn)->values()->all()[0] ?? null; }
        public function contains(callable $fn) { return $this->firstWhere($fn) !== null; }
        public function search($value) { return array_search($value, $this->items); }
    }

    class Str implements JsonSerializable
    {
        public function __construct(protected string $value) {}

        public function __toString(): string { return $this->value; }
        public function toString() { return $this->value; }
        public function jsonSerialize(): string { return $this->value; }
        public function replace($search, $replace) { return new static(str_replace($search, $replace, $this->value)); }
        public function ltrim($characters) { return new static(ltrim($this->value, $characters)); }
        public function prepend($prefix) { return new static($prefix . $this->value); }
        public function append($suffix) { return new static($this->value . $suffix); }
        public function basename() { return new static(basename($this->value)); }
        public function dirname() { return new static(dirname($this->value)); }
        public function when($condition, callable $fn) { return $condition ? $fn($this) : $this; }
        public function is($value) { return $this->value === (string) $value; }
        public function contains($needle) { return str_contains($this->value, $needle); }
        public function startsWith($needle) { return str_starts_with($this->value, $needle); }
        public function doesntEndWith($needle) { return !str_ends_with($this->value, $needle); }

        public function beforeLast($search)
        {
            $position = strrpos($this->value, $search);

            return new static($position === false ? $this->value : substr($this->value, 0, $position));
        }

        public function afterLast($search)
        {
            $position = strrpos($this->value, $search);

            return new static($position === false ? $this->value : substr($this->value, $position + strlen($search)));
        }
    }

    class LaraveNvim
    {
        public static function relativePath($path)
        {
            return ltrim(str_replace(base_path(), '', $path), DIRECTORY_SEPARATOR);
        }
    }

    class FakeViewFinder
    {
        public function getExtensions() { return ['blade.php', 'php']; }

        public function getPaths()
        {
            $views = base_path('resources/views');

            // Livewire 4 also registers its component locations as view paths.
            return FIXTURE_LIVEWIRE === 4 ? [$views, "{$views}/components", "{$views}/livewire"] : [$views];
        }

        public function getHints()
        {
            return [
                'pages' => [base_path('resources/views/pages')],
                'mail' => [base_path('vendor/acme/mail')],
            ];
        }
    }

    class FakeView
    {
        public function getFinder() { return new FakeViewFinder(); }
        public function getExtensions() { return $this->getFinder()->getExtensions(); }
    }

    class FakeLivewire
    {
        public function new(string $name)
        {
            if (!in_array($name, ['mobile.index', 'card', 'pages::home'], true)) {
                throw new Exception("Component [{$name}] not found");
            }
        }
    }

    function collect($items = []) { return new Collection($items instanceof Collection ? $items->all() : $items); }
    function str($value) { return new Str((string) $value); }
    function base_path($path = '') { return FIXTURE_ROOT . ($path === '' ? '' : DIRECTORY_SEPARATOR . ltrim($path, '/')); }
    function app($name) { return $name === 'view' ? new FakeView() : new FakeLivewire(); }

    function config($key, $default = null)
    {
        return [
            'livewire.component_namespaces' => ['pages' => base_path('resources/views/pages')],
            'livewire.component_locations' => [
                base_path('resources/views/components'),
                base_path('resources/views/livewire'),
            ],
        ][$key] ?? $default;
    }
}

namespace Livewire {
    class LivewireManager
    {
        public static $v4 = FIXTURE_LIVEWIRE === 4;
    }
}

namespace Illuminate\Support {
    class_alias(\Collection::class, Collection::class);
}

namespace Illuminate\Support\Facades {
    class File
    {
        public static function exists($path) { return file_exists(base_path((string) $path)); }
    }

    class Blade
    {
        public static function getClassComponentNamespaces() { return []; }
    }
}

namespace Symfony\Component\Finder {
    class Finder implements \IteratorAggregate
    {
        protected array $suffixes = [];
        protected string $path;

        public static function create() { return new static(); }
        public function files() { return $this; }

        public function name($patterns)
        {
            $this->suffixes = array_map(fn($pattern) => ltrim($pattern, '*'), (array) $patterns);

            return $this;
        }

        public function in($path)
        {
            $this->path = $path;

            return $this;
        }

        public function getIterator(): \Iterator
        {
            $files = new \RecursiveIteratorIterator(
                new \RecursiveDirectoryIterator($this->path, \FilesystemIterator::SKIP_DOTS)
            );

            foreach ($files as $file) {
                foreach ($this->suffixes as $suffix) {
                    if (str_ends_with($file->getFilename(), $suffix)) {
                        yield $file;
                        break;
                    }
                }
            }
        }
    }
}

namespace {
    // __TEMPLATE__
}
