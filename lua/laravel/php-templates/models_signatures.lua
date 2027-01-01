return [[
/**
 * Render a parameter default value as a PHPDoc expression.
 */
function laravel_nvim_parameter_default(\ReflectionParameter $param): string
{
    if ($param->isDefaultValueConstant()) {
        return '\\' . $param->getDefaultValueConstantName();
    }

    $value = $param->getDefaultValue();

    return match (true) {
        is_null($value) => 'null',
        is_scalar($value) => var_export($value, true),
        is_array($value) => '[]',
        is_object($value) => 'new \\' . get_class($value),
        default => 'null',
    };
}

/**
 * Render a reflected type as a PHPDoc type, with fully qualified class names so
 * it resolves from inside the namespace of any model.
 */
function laravel_nvim_reflected_type(?\ReflectionType $type): string
{
    $keywords = [
        'array', 'bool', 'callable', 'false', 'float', 'int', 'iterable', 'mixed', 'never', 'null',
        'object', 'parent', 'self', 'static', 'string', 'true', 'void',
    ];

    return preg_replace_callback(
        '/[^?|&()]+/',
        fn($match) => in_array(strtolower($match[0]), $keywords) ? $match[0] : '\\' . ltrim($match[0], '\\'),
        (string) $type
    );
}

/**
 * Build the PHPDoc parameter declaration for a reflected method parameter. A
 * docblock type, when given, replaces the usually less specific native type.
 */
function laravel_nvim_builder_parameter(\ReflectionParameter $param, ?string $docblockType = null): string
{
    $type = $docblockType ?? laravel_nvim_reflected_type($param->getType());

    $default = $param->isDefaultValueAvailable() ? ' = ' . laravel_nvim_parameter_default($param) : '';
    $declaration = ($param->isPassedByReference() ? '&' : '')
        . ($param->isVariadic() ? '...' : '')
        . '$' . $param->getName();

    return trim($type . ' ' . $declaration . $default);
}

/**
 * Read the type from a docblock @return tag, ignoring any description.
 * Returns null when the tag is absent.
 */
function laravel_nvim_docblock_tag_return(array $tags): ?string
{
    if (!isset($tags[0])) {
        return null;
    }

    $tag = $tags[0];

    if (method_exists($tag, 'getType') && $tag->getType() !== null) {
        return (string) $tag->getType();
    }

    return (string) $tag;
}

/**
 * Extract the return type expression from a docblock. Nested generic and
 * array-shape types such as "Collection<int, \stdClass>" and "int<0, max>"
 * are kept intact, while a trailing description is ignored.
 */
function laravel_nvim_docblock_return_type(string $docComment): ?string
{
    if (!preg_match('/@return[ \t]+([^\r\n]+)/', $docComment, $matches)) {
        return null;
    }

    $rest = trim($matches[1]);
    $depth = 0;
    $type = '';

    for ($i = 0, $length = strlen($rest); $i < $length; $i++) {
        $char = $rest[$i];

        if ($depth === 0 && ctype_space($char)) {
            break;
        }

        if (str_contains('<({[', $char)) {
            $depth++;
        } elseif (str_contains('>)}]', $char)) {
            $depth--;
        }

        $type .= $char;
    }

    return $type === '' ? null : $type;
}

/**
 * Resolve the builder return type, falling back to the @return tag because most
 * builder methods only declare the return type in the docblock.
 */
function laravel_nvim_builder_return_type(\ReflectionMethod $method): ?string
{
    $return = $method->getReturnType();

    if ($return !== null) {
        return laravel_nvim_reflected_type($return);
    }

    return laravel_nvim_docblock_return_type((string) $method->getDocComment());
}

/**
 * Map parameter names to the types of their docblock @param tags. Malformed and
 * untyped tags are skipped.
 */
function laravel_nvim_docblock_param_types(array $tags): array
{
    $types = [];

    foreach ($tags as $tag) {
        if (!method_exists($tag, 'getVariableName') || !method_exists($tag, 'getType')) {
            continue;
        }

        $type = (string) $tag->getType();

        if ($type !== '') {
            $types[$tag->getVariableName()] = $type;
        }
    }

    return $types;
}

/**
 * Resolve the parameters and return type of a method. Parameters always come
 * from reflection, because docblock tags carry no default values and can be
 * missing. The phpDocumentor factory, when available, only refines the types.
 */
function laravel_nvim_method_signature(\ReflectionMethod $method, $factory): array
{
    $types = [];
    $return = null;

    if ($factory !== null && $method->getDocComment() !== false) {
        $docblock = $factory->create($method->getDocComment());
        $types = laravel_nvim_docblock_param_types($docblock->getTagsByName('param'));
        $return = laravel_nvim_docblock_tag_return($docblock->getTagsByName('return'));
    }

    $params = array_map(
        fn(\ReflectionParameter $param) => laravel_nvim_builder_parameter($param, $types[$param->getName()] ?? null),
        $method->getParameters()
    );

    return [$params, $return ?? laravel_nvim_builder_return_type($method)];
}
]]
