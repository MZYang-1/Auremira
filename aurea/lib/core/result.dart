/// 跨层错误传递用 Result，禁止跨层抛异常（前端详细设计 §18）。
sealed class Result<T> {
  const Result();

  bool get isOk => this is Ok<T>;

  T? get valueOrNull => switch (this) {
    Ok<T>(:final value) => value,
    Err<T>() => null,
  };

  AppError? get errorOrNull => switch (this) {
    Ok<T>() => null,
    Err<T>(:final error) => error,
  };
}

class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;
}

class Err<T> extends Result<T> {
  const Err(this.error);

  final AppError error;
}

/// 面向开发者的错误。**不得直接展示给用户**——用户可见文案必须是完整句子。
class AppError {
  const AppError({
    required this.code,
    required this.message,
    this.cause,
  });

  /// 机器可读代码，例：`content_load_failed`
  final String code;

  /// 开发者可读描述
  final String message;

  final Object? cause;

  @override
  String toString() => 'AppError($code): $message';
}
