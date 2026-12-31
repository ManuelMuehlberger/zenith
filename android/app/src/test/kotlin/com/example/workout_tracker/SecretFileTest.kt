package com.example.workout_tracker

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey

/** The file with a key of its own. That of the keystore is only there on a phone. */
class SecretFileTest {
    @get:Rule
    val folder = TemporaryFolder()

    private fun newKey(): SecretKey = KeyGenerator.getInstance("AES").apply { init(256) }.generateKey()
    private var key = newKey()
    private val file by lazy { File(folder.root, "secrets") }
    private val secrets by lazy { SecretFile(file) { key } }

    @Test
    fun `keeps, replaces and removes`() {
        assertNull(secrets.read("a"))
        secrets.write("a", "pass wörd \"1\"")
        secrets.write("b", "")
        assertEquals("pass wörd \"1\"", SecretFile(file) { key }.read("a"))
        assertEquals("", secrets.read("b"))
        secrets.write("a", "other")
        assertEquals("other", secrets.read("a"))
        secrets.write("a", null)
        assertNull(secrets.read("a"))
        assertEquals("", secrets.read("b"))
        assertEquals(listOf("secrets"), folder.root.list()!!.toList())
    }

    @Test
    fun `says nothing in the file, and never the same twice`() {
        secrets.write("a", "password")
        val first = file.readText()
        assertFalse(first.contains("password"))
        secrets.write("a", "password")
        assertNotEquals(first, file.readText())
    }

    @Test
    fun `a lost key, a swapped text and a damaged file are as if nothing was there`() {
        secrets.write("a", "one")
        secrets.write("b", "two")
        val json = JSONObject(file.readText())
        file.writeText(json.put("a", json.getString("b")).toString())
        assertNull(secrets.read("a"))
        assertEquals("two", secrets.read("b"))

        key = newKey()
        assertNull(secrets.read("b"))
        secrets.write("b", "three")
        assertEquals("three", secrets.read("b"))

        secrets.clear()
        assertNull(secrets.read("b"))
        secrets.clear()

        file.writeText("{\"b\":")
        assertNull(secrets.read("b"))
        secrets.write("b", "four")
        assertEquals("four", secrets.read("b"))
    }
}
