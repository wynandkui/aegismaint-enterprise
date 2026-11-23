<?php

declare(strict_types=1);

namespace AegisMaint\Domain;

use DateTimeImmutable;
use DateTimeZone;
use InvalidArgumentException;

/**
 * Pure UTC-calendar preventive-maintenance recurrence calculator.
 *
 * This class does not create work orders or write to the database.
 */
final class PreventiveMaintenanceSchedule
{
    /**
     * @return list<string> Due dates in ISO YYYY-MM-DD form.
     */
    public static function dueDates(
        string $startsOn,
        int $intervalDays,
        string $windowFrom,
        string $windowThrough,
        ?string $endsOn = null,
        int $maxOccurrences = 1000
    ): array {
        if ($intervalDays < 1 || $intervalDays > 3650) {
            throw new InvalidArgumentException('intervalDays must be between 1 and 3650');
        }
        if ($maxOccurrences < 1 || $maxOccurrences > 10000) {
            throw new InvalidArgumentException('maxOccurrences must be between 1 and 10000');
        }

        $start = self::parseDate($startsOn);
        $from = self::parseDate($windowFrom);
        $through = self::parseDate($windowThrough);
        $end = $endsOn === null ? null : self::parseDate($endsOn);

        if ($through < $from || ($end !== null && $end < $start)) {
            throw new InvalidArgumentException('Invalid date window');
        }
        if ($from > $through || ($end !== null && $end < $from)) {
            return [];
        }
        $upper = $end !== null && $end < $through ? $end : $through;
        $startEpoch = intdiv($start->getTimestamp(), 86400);
        $fromEpoch = intdiv($from->getTimestamp(), 86400);
        $upperEpoch = intdiv($upper->getTimestamp(), 86400);
        $firstIndex = max(0, intdiv(max(0, $fromEpoch - $startEpoch) + $intervalDays - 1, $intervalDays));
        $results = [];

        $index = $firstIndex;
        while (true) {
            $dueEpoch = $startEpoch + $index * $intervalDays;
            if ($dueEpoch > $upperEpoch) {
                break;
            }
            if (count($results) >= $maxOccurrences) {
                throw new InvalidArgumentException('Too many due dates in requested window');
            }
            $results[] = gmdate('Y-m-d', $dueEpoch * 86400);
            $index++;
        }

        return $results;
    }

    private static function parseDate(string $value): DateTimeImmutable
    {
        if (!preg_match('/^\d{4}-\d{2}-\d{2}$/D', $value)) {
            throw new InvalidArgumentException('Date must be YYYY-MM-DD');
        }
        $date = DateTimeImmutable::createFromFormat('!Y-m-d', $value, new DateTimeZone('UTC'));
        if ($date === false || $date->format('Y-m-d') !== $value) {
            throw new InvalidArgumentException('Invalid calendar date');
        }

        return $date;
    }
}
