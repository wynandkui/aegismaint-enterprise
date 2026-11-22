<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use DomainException;

/** Authentication failure; never disclose whether a token expired or was revoked. */
final class InvalidSessionException extends DomainException
{
}
