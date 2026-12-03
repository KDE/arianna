if (typeof Map.prototype.getOrInsertComputed !== 'function') {
    const { get, has, set } = Map.prototype

    Object.defineProperty(Map.prototype, 'getOrInsertComputed', {
        configurable: true,
        writable: true,
        value: function getOrInsertComputed(key, callback) {
            const present = has.call(this, key)
            if (typeof callback !== 'function') throw new TypeError('Expected a callback')
            if (present) return get.call(this, key)

            const value = callback(key === 0 ? 0 : key)
            set.call(this, key, value)
            return value
        },
    })
}
