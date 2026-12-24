package com.example

import com.example.data.local.RoomBillingRecord
import com.example.data.sync.FirestoreBillingRecord
import com.example.data.sync.toFirestoreRecord
import com.example.data.sync.toRoomRecord
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SyncSecurityMappingTest {

    private val sampleRoomRecord = RoomBillingRecord(
        id = "XLK-INV-2026-12-7842",
        customerId = "cust-101",
        customerName = "Rahim Uddin",
        customerCode = "XLK-7842",
        amount = 1200.0,
        billingMonth = "2026-12",
        dueDate = "2026-12-10",
        isPaid = true,
        paidDate = "2026-12-08",
        paymentMethod = "BKASH",
        transactionId = "TXN-12345",
        syncStatus = "PENDING_UPLOAD"
    )

    @Test
    fun `toFirestoreRecord attaches ownerUid and marks record SYNCED`() {
        val cloud = sampleRoomRecord.toFirestoreRecord(ownerUid = "uid-abc-123")

        assertEquals("XLK-INV-2026-12-7842", cloud.id)
        assertEquals("uid-abc-123", cloud.ownerUid)
        assertEquals("cust-101", cloud.customerId)
        assertEquals("Rahim Uddin", cloud.customerName)
        assertEquals("XLK-7842", cloud.customerCode)
        assertEquals(1200.0, cloud.amount, 0.001)
        assertEquals("2026-12", cloud.billingMonth)
        assertEquals("2026-12-10", cloud.dueDate)
        assertTrue(cloud.isPaid)
        assertEquals("2026-12-08", cloud.paidDate)
        assertEquals("BKASH", cloud.paymentMethod)
        assertEquals("TXN-12345", cloud.transactionId)
        assertEquals("SYNCED", cloud.syncStatus)
    }

    @Test(expected = IllegalArgumentException::class)
    fun `toFirestoreRecord rejects blank ownerUid`() {
        sampleRoomRecord.toFirestoreRecord(ownerUid = "   ")
    }

    @Test
    fun `toRoomRecord falls back to document id when id is empty`() {
        val cloud = FirestoreBillingRecord(
            id = "",
            ownerUid = "uid-abc-123",
            customerId = "cust-202",
            customerName = "Karim Hossain",
            customerCode = "XLK-9001",
            amount = 850.5,
            billingMonth = "2026-12",
            dueDate = "2026-12-15",
            isPaid = false
        )

        val local = cloud.toRoomRecord(fallbackId = "doc-fallback-99", nowMs = 1_700_000_000_000L)

        assertEquals("doc-fallback-99", local.id)
        assertEquals("cust-202", local.customerId)
        assertEquals("SYNCED", local.syncStatus)
        assertEquals(1_700_000_000_000L, local.lastSyncedAt)
        assertEquals(1_700_000_000_000L, local.updatedAt)
        assertNull(local.paidDate)
        assertNull(local.paymentMethod)
        assertNull(local.transactionId)
    }

    @Test
    fun `toRoomRecord prefers explicit id over fallback id`() {
        val cloud = FirestoreBillingRecord(
            id = "explicit-id-1",
            ownerUid = "uid-abc-123",
            customerId = "cust-303",
            amount = 500.0,
            billingMonth = "2026-12",
            dueDate = "2026-12-20",
            isPaid = true
        )

        val local = cloud.toRoomRecord(fallbackId = "doc-fallback-99", nowMs = 42L)

        assertEquals("explicit-id-1", local.id)
        assertEquals(42L, local.lastSyncedAt)
    }
}
