<?php

declare(strict_types=1);

namespace AegisMaint\Security;

use PDO;
use RuntimeException;
use Throwable;

/**
 * Runs authorized database work with verified audit context in one transaction.
 *
 * Only trusted application services may call this class. The PDO connection
 * must be a restricted runtime account; it must never accept arbitrary SQL
 * from clients. This is a foundation component, not an authentication service.
 */
final class AuditedTransaction
{
    public function __construct(private readonly PDO $database, private readonly AuditContextSigner $signer)
    {
    }

    /**
     * @template T
     * @param callable(PDO):T $work Trusted, already-authorized application operation.
     * @return T
     */
    public function execute(string $verifiedActor, int $authorizedTenantId, string $requestId, callable $work): mixed
    {
        if ($this->database->inTransaction()) {
            throw new RuntimeException('Nested audited transactions are forbidden');
        }
        $this->database->beginTransaction();
        try {
            // txid_current() must be obtained inside the same transaction that writes.
            $transactionId = (string) $this->database->query('SELECT txid_current()')->fetchColumn();
            $context = $this->signer->sign($verifiedActor, $authorizedTenantId, $requestId, $transactionId);
            foreach (
                [
                'actor_ref' => $context['actor'],
                'tenant_id' => $context['tenant'],
                'request_id' => $context['request'],
                'key_name' => $context['key'],
                'signature' => $context['signature'],
                ] as $setting => $value
            ) {
                // set_config(..., true) is transaction-local and cannot leak via pooled sessions.
                $statement = $this->database->prepare('SELECT set_config(:setting, :value, true)');
                $statement->execute(['setting' => 'aegismaint.' . $setting, 'value' => $value]);
            }
            $result = $work($this->database);
            $this->database->commit();
            return $result;
        } catch (Throwable $error) {
            if ($this->database->inTransaction()) {
                $this->database->rollBack();
            }
            throw $error;
        }
    }
}
