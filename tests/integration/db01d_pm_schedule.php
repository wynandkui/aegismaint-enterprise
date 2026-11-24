<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/Domain/PreventiveMaintenanceSchedule.php';

use AegisMaint\Domain\PreventiveMaintenanceSchedule as Schedule;

function expectDates(array $expected, array $actual, string $case): void
{
    if ($expected !== $actual) {
        throw new RuntimeException($case . ': expected ' . json_encode($expected) . ', got ' . json_encode($actual));
    }
}

function expectInvalid(callable $call, string $case): void
{
    try {
        $call();
    } catch (InvalidArgumentException $exception) {
        return;
    }
    throw new RuntimeException($case . ': expected InvalidArgumentException');
}

expectDates(
    ['2026-01-01', '2026-01-08', '2026-01-15'],
    Schedule::dueDates('2026-01-01', 7, '2026-01-01', '2026-01-20'),
    'weekly'
);
expectDates(
    ['2026-01-08', '2026-01-15'],
    Schedule::dueDates('2026-01-01', 7, '2026-01-04', '2026-01-20', '2026-01-15'),
    'window and end'
);
expectDates(
    ['2024-02-29', '2024-03-01'],
    Schedule::dueDates('2024-02-28', 1, '2024-02-29', '2024-03-01'),
    'leap year'
);
expectDates([], Schedule::dueDates('2026-05-01', 7, '2026-01-01', '2026-01-31'), 'before start');
expectDates([], Schedule::dueDates('2026-01-01', 7, '2026-03-01', '2026-03-31', '2026-02-01'), 'after end');
expectInvalid(static fn () => Schedule::dueDates('2026-02-30', 7, '2026-01-01', '2026-01-31'), 'invalid date');
expectInvalid(static fn () => Schedule::dueDates('2026-01-01', 0, '2026-01-01', '2026-01-31'), 'invalid interval');
expectInvalid(static fn () => Schedule::dueDates('2026-01-01', 1, '2026-02-01', '2026-01-01'), 'reversed window');
expectInvalid(static fn () => Schedule::dueDates('2026-01-01', 1, '2026-01-01', '2026-01-31', null, 2), 'occurrence cap');

echo "PASS: DB-01D UTC PM schedule recurrence boundary tests\n";
