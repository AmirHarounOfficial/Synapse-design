<?php

namespace App\Enums;

/**
 * The three roles of SchooKeep Jordan. The nurse runs the app for the school;
 * parents see only their own children; bus drivers see only their own routes.
 */
enum Role: string
{
    case Nurse = 'nurse';
    case Parent = 'parent';
    case BusDriver = 'bus_driver';

    public static function values(): array
    {
        return array_map(fn (self $r) => $r->value, self::cases());
    }

    /** Roles a nurse may give to a school account (parents join by invitation). */
    public static function staffValues(): array
    {
        return [self::Nurse->value, self::BusDriver->value];
    }
}
